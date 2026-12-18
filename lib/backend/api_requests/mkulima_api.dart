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
}
