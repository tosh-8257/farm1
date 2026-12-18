import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '/app_state.dart';
import '/backend/api_requests/business_ops_api.dart';
import '/backend/services/api_service.dart';
import '/core/app_config.dart';

class MkulimaStreamEvent {
  const MkulimaStreamEvent({
    required this.type,
    this.content,
    this.data,
  });

  /// 'meta' | 'delta' | 'done' | 'error'
  final String type;
  final String? content;
  final Map<String, dynamic>? data;
}

/// Phase 1 Mkulima AI API client (/api/v1/mkulima/*).
/// All prepaid wallet reservations, settlements, and customer-facing
/// "Mkulima Usage Fees" sanitization are enforced by the backend.
class MkulimaApi {
  MkulimaApi._();

  static http.Client? testClient;

  static Map<String, dynamic> _d(Map<String, dynamic> r) =>
      r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;

  static Future<List<Map<String, dynamic>>> conversations() async =>
      BusinessOpsApi.list(
        await ApiService.request(method: 'GET', path: '/mkulima/conversations'),
      );

  static Future<Map<String, dynamic>> conversation(String id) async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/conversations/$id',
        ),
      );

  static Future<Map<String, dynamic>> renameConversation(
    String id,
    String title,
  ) async =>
      _d(
        await ApiService.request(
          method: 'PATCH',
          path: '/mkulima/conversations/$id',
          body: {'title': title},
        ),
      );

  static Future<void> deleteConversation(String id) => ApiService.request(
        method: 'DELETE',
        path: '/mkulima/conversations/$id',
      );

  static Future<Map<String, dynamic>> chat({
    required String message,
    String? conversationId,
    String? idempotencyKey,
    String? language,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/chat',
          timeoutSeconds: 60,
          body: {
            'message': message,
            'stream': false,
            if (conversationId != null) 'conversation_id': conversationId,
            if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
            if (language != null && language.isNotEmpty) 'language': language,
          },
        ),
      );

  /// Real SSE streaming chat against POST /api/v1/mkulima/chat.
  /// Throws [ApiServiceException] (e.g. statusCode 402 for insufficient balance
  /// or spending limit exceeded) before streaming starts if pre-auth fails.
  static Stream<MkulimaStreamEvent> streamChat({
    required String message,
    String? conversationId,
    String? idempotencyKey,
    String? language,
  }) async* {
    final token = await FFAppState().getActiveAccessToken();
    final client = testClient ?? http.Client();
    final shouldClose = testClient == null;
    try {
      final req = http.Request(
        'POST',
        Uri.parse('${AppConfig.api}/mkulima/chat'),
      )
        ..headers.addAll({
          'Content-Type': 'application/json',
          'Accept': 'text/event-stream',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        })
        ..body = jsonEncode({
          'message': message,
          'stream': true,
          if (conversationId != null) 'conversation_id': conversationId,
          if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
          if (language != null && language.isNotEmpty) 'language': language,
        });

      final streamed = await client.send(req).timeout(
            const Duration(seconds: 60),
          );

      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final raw = await streamed.stream.bytesToString();
        Map<String, dynamic>? parsed;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) parsed = decoded;
        } catch (_) {}
        final msg = parsed?['message']?.toString() ??
            'Mkulima could not complete that request.';
        throw ApiServiceException(
          statusCode: streamed.statusCode,
          message: msg,
          code: parsed?['code']?.toString(),
          data: parsed,
        );
      }

      var currentEvent = 'message';
      var buffer = '';
      await for (final chunk in streamed.stream.transform(utf8.decoder)) {
        buffer += chunk;
        final lines = buffer.split(RegExp(r'\r?\n'));
        buffer = lines.removeLast();
        for (final rawLine in lines) {
          final line = rawLine.trim();
          if (line.isEmpty) {
            currentEvent = 'message';
            continue;
          }
          if (line.startsWith('event:')) {
            currentEvent = line.substring(6).trim();
            continue;
          }
          if (line.startsWith('data:')) {
            final payload = line.substring(5).trim();
            if (payload.isEmpty || payload == '[DONE]') continue;
            Map<String, dynamic>? map;
            try {
              final decoded = jsonDecode(payload);
              if (decoded is Map<String, dynamic>) map = decoded;
            } catch (_) {}
            if (currentEvent == 'delta') {
              final delta = map?['content']?.toString() ?? '';
              if (delta.isNotEmpty) {
                yield MkulimaStreamEvent(type: 'delta', content: delta);
              }
            } else if (currentEvent == 'meta') {
              yield MkulimaStreamEvent(type: 'meta', data: map);
            } else if (currentEvent == 'done') {
              yield MkulimaStreamEvent(type: 'done', data: map);
            } else if (currentEvent == 'error') {
              yield MkulimaStreamEvent(
                type: 'error',
                content: map?['message']?.toString() ?? 'Stream error',
                data: map,
              );
            }
          }
        }
      }
    } finally {
      if (shouldClose) client.close();
    }
  }

  // ---------- Customer-Facing Billing ("Mkulima Usage Fees" ONLY) ----------

  static Future<Map<String, dynamic>> billingUsage() async => _d(
        await ApiService.request(method: 'GET', path: '/mkulima/billing/usage'),
      );

  static Future<List<Map<String, dynamic>>> billingHistory({
    int limit = 50,
    int offset = 0,
  }) async {
    final res = _d(
      await ApiService.request(
        method: 'GET',
        path: '/mkulima/billing/history?limit=$limit&offset=$offset',
      ),
    );
    final items = res['items'];
    if (items is List) {
      return items
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  static Future<Map<String, dynamic>> billingReceipt(String id) async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/billing/receipt/$id',
        ),
      );

  static Future<Map<String, dynamic>> billingEstimate({
    int? promptChars,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/billing/estimate',
          body: {if (promptChars != null) 'prompt_chars': promptChars},
        ),
      );

  static Future<Map<String, dynamic>> billingLimits() async => _d(
        await ApiService.request(method: 'GET', path: '/mkulima/billing/limits'),
      );

  static Future<Map<String, dynamic>> updateBillingLimits({
    double? perOperationLimitFarm,
    double? dailyLimitFarm,
    double? monthlyLimitFarm,
    bool clearPerOperation = false,
    bool clearDaily = false,
    bool clearMonthly = false,
  }) async =>
      _d(
        await ApiService.request(
          method: 'PATCH',
          path: '/mkulima/billing/limits',
          body: {
            if (clearPerOperation)
              'per_operation_limit_farm': null
            else if (perOperationLimitFarm != null)
              'per_operation_limit_farm': perOperationLimitFarm,
            if (clearDaily)
              'daily_limit_farm': null
            else if (dailyLimitFarm != null)
              'daily_limit_farm': dailyLimitFarm,
            if (clearMonthly)
              'monthly_limit_farm': null
            else if (monthlyLimitFarm != null)
              'monthly_limit_farm': monthlyLimitFarm,
          },
        ),
      );

  static List<Map<String, dynamic>> _l(Map<String, dynamic> r) {
    final d = r['data'];
    if (d is List) {
      return d
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  // ---------- Phase 2: Agents (15 Built-In + Custom) ----------

  static Future<List<Map<String, dynamic>>> agents({String? search}) async {
    final q = search != null && search.trim().isNotEmpty
        ? '?search=${Uri.encodeQueryComponent(search.trim())}'
        : '';
    return _l(
      await ApiService.request(method: 'GET', path: '/mkulima/agents$q'),
    );
  }

  static Future<Map<String, dynamic>> agentsWithCatalog({
    String? search,
  }) async {
    final q = search != null && search.trim().isNotEmpty
        ? '?search=${Uri.encodeQueryComponent(search.trim())}'
        : '';
    final raw = await ApiService.request(
      method: 'GET',
      path: '/mkulima/agents$q',
    );
    final items = raw['data'] is List
        ? (raw['data'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    final catalog = raw['catalog'] is Map
        ? Map<String, dynamic>.from(raw['catalog'] as Map)
        : <String, dynamic>{};
    return {'agents': items, 'catalog': catalog};
  }

  static Future<Map<String, dynamic>> createAgent(
    Map<String, dynamic> body,
  ) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/agents',
          body: body,
        ),
      );

  static Future<Map<String, dynamic>> updateAgent(
    String id,
    Map<String, dynamic> body,
  ) async =>
      _d(
        await ApiService.request(
          method: 'PATCH',
          path: '/mkulima/agents/$id',
          body: body,
        ),
      );

  static Future<void> deleteAgent(String id) async {
    await ApiService.request(method: 'DELETE', path: '/mkulima/agents/$id');
  }

  static Future<Map<String, dynamic>> testAgent(
    String id, {
    required String prompt,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/agents/$id/test',
          body: {
            'prompt': prompt,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  // ---------- Phase 2: @Mentions, Multi-Agent & Continuous Chat Tasks ----------

  static Future<Map<String, dynamic>> orchestrateChat({
    required String message,
    String? conversationId,
    String? idempotencyKey,
    List<String>? mentionedAgentIds,
    List<String>? mentionedHandles,
    bool background = false,
    bool autoSelectAgent = false,
    String? targetTaskId,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/chat',
          body: {
            'message': message,
            'stream': false,
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
            if (mentionedAgentIds != null && mentionedAgentIds.isNotEmpty)
              'mentioned_agent_ids': mentionedAgentIds,
            if (mentionedHandles != null && mentionedHandles.isNotEmpty)
              'mentioned_handles': mentionedHandles,
            if (background) 'background': true,
            if (autoSelectAgent) 'auto_select_agent': true,
            if (targetTaskId != null && targetTaskId.isNotEmpty)
              'target_task_id': targetTaskId,
          },
        ),
      );

  static Future<List<Map<String, dynamic>>> tasks({
    String? conversationId,
    String? status,
    int limit = 50,
  }) async {
    final params = <String>['limit=$limit'];
    if (conversationId != null && conversationId.isNotEmpty) {
      params.add('conversation_id=${Uri.encodeQueryComponent(conversationId)}');
    }
    if (status != null && status.isNotEmpty) {
      params.add('status=${Uri.encodeQueryComponent(status)}');
    }
    return _l(
      await ApiService.request(
        method: 'GET',
        path: '/mkulima/tasks?${params.join('&')}',
      ),
    );
  }

  static Future<Map<String, dynamic>> task(String id) async => _d(
        await ApiService.request(method: 'GET', path: '/mkulima/tasks/$id'),
      );

  static Future<Map<String, dynamic>> cancelTask(String id) async => _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/tasks/$id/cancel',
        ),
      );

  static Future<Map<String, dynamic>> continueTask(
    String id, {
    String? prompt,
    bool background = false,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/tasks/$id/continue',
          body: {
            if (prompt != null && prompt.trim().isNotEmpty)
              'prompt': prompt.trim(),
            if (background) 'background': true,
          },
        ),
      );

  // ── Phase 3: Web & X Search, Media, Documents, Coding & Call Mkulima Voice ─

  static Future<Map<String, dynamic>> search({
    required String query,
    String mode = 'web',
    String? conversationId,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/search',
          timeoutSeconds: 60,
          body: {
            'query': query,
            'mode': mode,
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> generateImage({
    required String prompt,
    String? conversationId,
    String? referenceFileId,
    String? aspectRatio,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/media/image',
          timeoutSeconds: 75,
          body: {
            'prompt': prompt,
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (referenceFileId != null && referenceFileId.isNotEmpty)
              'reference_file_id': referenceFileId,
            if (aspectRatio != null && aspectRatio.isNotEmpty)
              'aspect_ratio': aspectRatio,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> generateVideo({
    required String prompt,
    String? conversationId,
    String? referenceFileId,
    int? durationSeconds,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/media/video',
          timeoutSeconds: 60,
          body: {
            'prompt': prompt,
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (referenceFileId != null && referenceFileId.isNotEmpty)
              'reference_file_id': referenceFileId,
            if (durationSeconds != null) 'duration_seconds': durationSeconds,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<List<Map<String, dynamic>>> generations({
    String? mediaType,
  }) async {
    final q = (mediaType != null && mediaType.isNotEmpty)
        ? '?media_type=${Uri.encodeQueryComponent(mediaType)}'
        : '';
    return _l(
      await ApiService.request(
        method: 'GET',
        path: '/mkulima/media/generations$q',
      ),
    );
  }

  static Future<Map<String, dynamic>> generation(String id) async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/media/generations/$id',
        ),
      );

  static Future<Map<String, dynamic>> uploadFileBase64({
    required String filename,
    required String mimeType,
    required String contentBase64,
    String? conversationId,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/files/upload',
          body: {
            'filename': filename,
            'mime_type': mimeType,
            'content_base64': contentBase64,
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
          },
        ),
      );

  static Future<List<Map<String, dynamic>>> files({
    String? conversationId,
  }) async {
    final q = (conversationId != null && conversationId.isNotEmpty)
        ? '?conversation_id=${Uri.encodeQueryComponent(conversationId)}'
        : '';
    return _l(
      await ApiService.request(method: 'GET', path: '/mkulima/files$q'),
    );
  }

  static Future<void> deleteFile(String id) => ApiService.request(
        method: 'DELETE',
        path: '/mkulima/files/$id',
      );

  static Future<Map<String, dynamic>> analyzeFiles({
    required List<String> fileIds,
    String mode = 'summarize',
    String? prompt,
    String? conversationId,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/files/analyze',
          timeoutSeconds: 60,
          body: {
            'file_ids': fileIds,
            'mode': mode,
            if (prompt != null && prompt.trim().isNotEmpty)
              'prompt': prompt.trim(),
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> codingAssist({
    required String prompt,
    String action = 'generate',
    String? code,
    String? language,
    String? conversationId,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/coding/assist',
          timeoutSeconds: 60,
          body: {
            'action': action,
            'prompt': prompt,
            if (code != null && code.isNotEmpty) 'code': code,
            if (language != null && language.isNotEmpty) 'language': language,
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> startVoiceSession({
    String? conversationId,
    String? voice,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/voice/session',
          body: {
            if (conversationId != null && conversationId.isNotEmpty)
              'conversation_id': conversationId,
            if (voice != null && voice.isNotEmpty) 'voice': voice,
            if (idempotencyKey != null && idempotencyKey.isNotEmpty)
              'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> voiceHeartbeat(
    String sessionId, {
    required int durationSeconds,
    List<Map<String, dynamic>>? transcriptChunk,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/voice/session/$sessionId/heartbeat',
          body: {
            'duration_seconds': durationSeconds,
            if (transcriptChunk != null && transcriptChunk.isNotEmpty)
              'transcript_chunk': transcriptChunk,
          },
        ),
      );

  static Future<Map<String, dynamic>> endVoiceSession(
    String sessionId, {
    int? durationSeconds,
    List<Map<String, dynamic>>? transcript,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/voice/session/$sessionId/end',
          body: {
            if (durationSeconds != null) 'duration_seconds': durationSeconds,
            if (transcript != null && transcript.isNotEmpty)
              'transcript': transcript,
          },
        ),
      );

  // ── Phase 4: App Builder Projects ──────────────────────────────────────────

  static Future<Map<String, dynamic>> listProjects() async =>
      _d(await ApiService.request(method: 'GET', path: '/mkulima/projects'));

  static Future<Map<String, dynamic>> createProject({
    required String name,
    String projectType = 'website',
    String? description,
    String? prompt,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/projects',
          body: {
            'name': name,
            'project_type': projectType,
            if (description != null && description.isNotEmpty)
              'description': description,
            if (prompt != null && prompt.isNotEmpty) 'prompt': prompt,
          },
        ),
      );

  static Future<Map<String, dynamic>> getProject(String projectId) async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/projects/$projectId',
        ),
      );

  static Future<Map<String, dynamic>> deleteProject(String projectId) async =>
      _d(
        await ApiService.request(
          method: 'DELETE',
          path: '/mkulima/projects/$projectId',
        ),
      );

  static Future<Map<String, dynamic>> upsertProjectFiles(
    String projectId,
    List<Map<String, dynamic>> files, {
    String? summary,
  }) async =>
      _d(
        await ApiService.request(
          method: 'PUT',
          path: '/mkulima/projects/$projectId/files',
          body: {
            'files': files,
            if (summary != null && summary.isNotEmpty) 'summary': summary,
          },
        ),
      );

  static Future<Map<String, dynamic>> iterateProject(
    String projectId, {
    required String prompt,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/projects/$projectId/iterate',
          body: {'prompt': prompt},
        ),
      );

  static Future<Map<String, dynamic>> getProjectPreview(
    String projectId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/projects/$projectId/preview',
        ),
      );

  static Future<Map<String, dynamic>> testProject(String projectId) async => _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/projects/$projectId/test',
          body: const {},
        ),
      );

  static Future<Map<String, dynamic>> deployProject(
    String projectId, {
    required bool confirmed,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/projects/$projectId/deploy',
          body: {'confirmed': confirmed},
        ),
      );

  static Future<Map<String, dynamic>> getProjectHistory(
    String projectId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/projects/$projectId/history',
        ),
      );

  static Future<Map<String, dynamic>> rollbackProject(
    String projectId,
    int version,
  ) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/projects/$projectId/rollback/$version',
          body: const {},
        ),
      );

  // ── Phase 4: Connect Apps & External Integrations ──────────────────────────

  static Future<Map<String, dynamic>> listIntegrations() async =>
      _d(await ApiService.request(method: 'GET', path: '/mkulima/integrations'));

  static Future<Map<String, dynamic>> connectIntegration(
    String integrationIdOrSlug, {
    String? displayName,
    String? baseUrl,
    String? apiKey,
    String? accessToken,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/integrations/$integrationIdOrSlug/connect',
          body: {
            if (displayName != null && displayName.isNotEmpty)
              'display_name': displayName,
            if (baseUrl != null && baseUrl.isNotEmpty) 'base_url': baseUrl,
            if (apiKey != null && apiKey.isNotEmpty) 'api_key': apiKey,
            if (accessToken != null && accessToken.isNotEmpty)
              'access_token': accessToken,
          },
        ),
      );

  static Future<Map<String, dynamic>> listConnections() async =>
      _d(await ApiService.request(method: 'GET', path: '/mkulima/connections'));

  static Future<Map<String, dynamic>> updateConnectionPermissions(
    String connectionId,
    List<Map<String, dynamic>> permissions,
  ) async =>
      _d(
        await ApiService.request(
          method: 'PATCH',
          path: '/mkulima/connections/$connectionId/permissions',
          body: {'permissions': permissions},
        ),
      );

  static Future<Map<String, dynamic>> disconnectConnection(
    String connectionId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'DELETE',
          path: '/mkulima/connections/$connectionId',
        ),
      );

  static Future<Map<String, dynamic>> invokeConnection(
    String connectionId, {
    required String actionKey,
    String? method,
    String? path,
    String? toolName,
    Map<String, dynamic>? payload,
    bool confirmed = false,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/connections/$connectionId/invoke',
          body: {
            'action_key': actionKey,
            if (method != null) 'method': method,
            if (path != null) 'path': path,
            if (toolName != null) 'tool_name': toolName,
            if (payload != null) 'payload': payload,
            'confirmed': confirmed,
          },
        ),
      );

  static Future<Map<String, dynamic>> listConnectionLogs(
    String connectionId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/connections/$connectionId/logs',
        ),
      );

  // ── Phase 5: Persistent Virtual Computer (Vultr API v2) ────────────────────

  static Future<Map<String, dynamic>> listComputers() async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/computers',
        ),
      );

  static Future<Map<String, dynamic>> provisionComputer({
    String? name,
    String? region,
    String? plan,
    int? storageLimitGb,
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/provision',
          body: {
            if (name != null) 'name': name,
            if (region != null) 'region': region,
            if (plan != null) 'plan': plan,
            if (storageLimitGb != null) 'storage_limit_gb': storageLimitGb,
            if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> getComputerStatus(
    String computerId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/computers/$computerId/status',
        ),
      );

  static Future<Map<String, dynamic>> startComputer(
    String computerId, {
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/start',
          body: {
            if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> stopComputer(String computerId) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/stop',
        ),
      );

  static Future<Map<String, dynamic>> restartComputer(
    String computerId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/restart',
        ),
      );

  static Future<Map<String, dynamic>> emergencyStopComputer(
    String computerId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/emergency-stop',
        ),
      );

  static Future<Map<String, dynamic>> createComputerSession(
    String computerId, {
    String controlMode = 'manual',
    String? idempotencyKey,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/session',
          body: {
            'control_mode': controlMode,
            if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
          },
        ),
      );

  static Future<Map<String, dynamic>> computerSessionHeartbeat(
    String computerId,
    String sessionId, {
    required int durationSeconds,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/session/$sessionId/heartbeat',
          body: {'duration_seconds': durationSeconds},
        ),
      );

  static Future<Map<String, dynamic>> endComputerSession(
    String computerId,
    String sessionId, {
    int? durationSeconds,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/session/$sessionId/end',
          body: {
            if (durationSeconds != null) 'duration_seconds': durationSeconds,
          },
        ),
      );

  static Future<Map<String, dynamic>> setComputerControlMode(
    String computerId, {
    required String controlMode,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/control-mode',
          body: {'control_mode': controlMode},
        ),
      );

  static Future<Map<String, dynamic>> listComputerFiles(
    String computerId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/computers/$computerId/files',
        ),
      );

  static Future<Map<String, dynamic>> upsertComputerFile(
    String computerId, {
    required String filePath,
    String? contentText,
    String? mimeType,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/computers/$computerId/files',
          body: {
            'file_path': filePath,
            if (contentText != null) 'content_text': contentText,
            if (mimeType != null) 'mime_type': mimeType,
          },
        ),
      );

  static Future<Map<String, dynamic>> deleteComputerFile(
    String computerId,
    String fileId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'DELETE',
          path: '/mkulima/computers/$computerId/files/$fileId',
        ),
      );

  static Future<Map<String, dynamic>> listComputerAuditLogs(
    String computerId,
  ) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/computers/$computerId/audit',
        ),
      );

  // ── Phase 6: Automations ─────────────────────────────────────────────
  static Future<Map<String, dynamic>> listAutomations() async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/automations',
        ),
      );

  static Future<Map<String, dynamic>> createAutomation({
    required String name,
    required String prompt,
    String triggerType = 'schedule',
    String? cronExpression,
    String? eventType,
    String? description,
    String? agentId,
    double? maxCostPerRunFarm,
  }) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/automations',
          body: {
            'name': name,
            'prompt': prompt,
            'trigger_type': triggerType,
            if (cronExpression != null && cronExpression.isNotEmpty)
              'cron_expression': cronExpression,
            if (eventType != null && eventType.isNotEmpty)
              'event_type': eventType,
            if (description != null && description.isNotEmpty)
              'description': description,
            if (agentId != null && agentId.isNotEmpty) 'agent_id': agentId,
            if (maxCostPerRunFarm != null)
              'max_cost_per_run_farm': maxCostPerRunFarm,
          },
        ),
      );

  static Future<Map<String, dynamic>> updateAutomation(
    String id,
    Map<String, dynamic> patch,
  ) async =>
      _d(
        await ApiService.request(
          method: 'PATCH',
          path: '/mkulima/automations/' + id,
          body: patch,
        ),
      );

  static Future<Map<String, dynamic>> deleteAutomation(String id) async => _d(
        await ApiService.request(
          method: 'DELETE',
          path: '/mkulima/automations/' + id,
        ),
      );

  static Future<Map<String, dynamic>> pauseAutomation(String id) async => _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/automations/' + id + '/pause',
        ),
      );

  static Future<Map<String, dynamic>> resumeAutomation(String id) async => _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/automations/' + id + '/resume',
        ),
      );

  static Future<Map<String, dynamic>> runAutomation(String id) async => _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/automations/' + id + '/run',
          body: const <String, dynamic>{},
        ),
      );

  static Future<Map<String, dynamic>> listAutomationRuns(
    String id, {
    int limit = 30,
  }) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/automations/' + id + '/runs?limit=' + limit.toString(),
        ),
      );

  // ── Phase 6: Admin Dashboard & Monitoring (ADMIN / SUPER_ADMIN only) ─
  static Future<Map<String, dynamic>> adminOverview({int days = 30}) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/admin/overview?days=' + days.toString(),
        ),
      );

  static Future<Map<String, dynamic>> adminFinance({
    int days = 30,
    int limit = 50,
  }) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/admin/finance?days=' + days.toString() + '&limit=' + limit.toString(),
        ),
      );

  static Future<Map<String, dynamic>> adminListPricing() async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/admin/pricing',
        ),
      );

  static Future<Map<String, dynamic>> adminUpdatePricing(
    String modelKey,
    Map<String, dynamic> body,
  ) async =>
      _d(
        await ApiService.request(
          method: 'PUT',
          path: '/mkulima/admin/pricing/' + Uri.encodeComponent(modelKey),
          body: body,
        ),
      );

  static Future<Map<String, dynamic>> adminMonitoring() async => _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/admin/monitoring',
        ),
      );

  static Future<Map<String, dynamic>> adminListAlerts({
    bool includeResolved = false,
  }) async =>
      _d(
        await ApiService.request(
          method: 'GET',
          path: '/mkulima/admin/alerts?include_resolved=' + includeResolved.toString(),
        ),
      );

  static Future<Map<String, dynamic>> adminAcknowledgeAlert(String id) async =>
      _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/admin/alerts/' + id + '/acknowledge',
        ),
      );

  static Future<Map<String, dynamic>> adminResolveAlert(String id) async => _d(
        await ApiService.request(
          method: 'POST',
          path: '/mkulima/admin/alerts/' + id + '/resolve',
        ),
      );
}
