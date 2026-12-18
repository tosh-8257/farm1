import '/backend/services/api_service.dart';

/// API client for FARM Community Group Chat, Official Announcements,
/// Business Campaign Marketplace, Business Campaign Manager, and FAM Conversion.
class CommunityCampaignsApi {
  static Future<Map<String, dynamic>> _map(Future<dynamic> req) async {
    final res = await req;
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return <String, dynamic>{'data': res};
  }

  static Future<Map<String, dynamic>> getChatInfo() =>
      _map(ApiService.request(method: 'GET', path: '/community/chat/info'));

  static Future<Map<String, dynamic>> listMessages({int limit = 40, String? beforeId, String? afterTimestamp}) {
    final q = <String>['limit=' + limit.toString()];
    if (beforeId != null && beforeId.isNotEmpty) q.add('beforeId=' + Uri.encodeQueryComponent(beforeId));
    if (afterTimestamp != null && afterTimestamp.isNotEmpty) q.add('afterTimestamp=' + Uri.encodeQueryComponent(afterTimestamp));
    return _map(ApiService.request(method: 'GET', path: '/community/chat/messages?' + q.join('&')));
  }

  static Future<Map<String, dynamic>> sendMessage({
    required String body,
    String? replyToId,
    String? idempotencyKey,
    List<Map<String, dynamic>>? attachments,
  }) =>
      _map(ApiService.request(method: 'POST', path: '/community/chat/messages', body: {
        'body': body,
        if (replyToId != null) 'reply_to_id': replyToId,
        if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
        if (attachments != null && attachments.isNotEmpty) 'attachments': attachments,
      }));

  static Future<Map<String, dynamic>> editMessage(String id, String body) =>
      _map(ApiService.request(method: 'PATCH', path: '/community/chat/messages/' + id, body: {'body': body}));

  static Future<Map<String, dynamic>> retractMessage(String id) =>
      _map(ApiService.request(method: 'DELETE', path: '/community/chat/messages/' + id));

  static Future<Map<String, dynamic>> toggleReaction(String id, String emoji) =>
      _map(ApiService.request(method: 'POST', path: '/community/chat/messages/' + id + '/reactions', body: {'emoji': emoji}));

  static Future<Map<String, dynamic>> reportMessage(String id, {required String category, required String reason}) =>
      _map(ApiService.request(method: 'POST', path: '/community/chat/messages/' + id + '/reports', body: {
        'category': category,
        'reason': reason,
      }));

  static Future<Map<String, dynamic>> listAnnouncements() =>
      _map(ApiService.request(method: 'GET', path: '/community/announcements'));

  static Future<Map<String, dynamic>> updatePreferences(Map<String, dynamic> prefs) =>
      _map(ApiService.request(method: 'PATCH', path: '/community/preferences', body: prefs));

  // --- Marketplace ---
  static Future<Map<String, dynamic>> listCategories() =>
      _map(ApiService.request(method: 'GET', path: '/community/marketplace/categories'));

  static Future<Map<String, dynamic>> listMarketplaceCampaigns({String? q, String? category, String? sort}) {
    final params = <String>[];
    if (q != null && q.trim().isNotEmpty) params.add('q=' + Uri.encodeQueryComponent(q.trim()));
    if (category != null && category.isNotEmpty) params.add('category=' + Uri.encodeQueryComponent(category));
    if (sort != null && sort.isNotEmpty) params.add('sort=' + Uri.encodeQueryComponent(sort));
    final suffix = params.isEmpty ? '' : '?' + params.join('&');
    return _map(ApiService.request(method: 'GET', path: '/community/marketplace/campaigns' + suffix));
  }

  static Future<Map<String, dynamic>> getCampaignDetail(String id) =>
      _map(ApiService.request(method: 'GET', path: '/community/marketplace/campaigns/' + id));

  static Future<Map<String, dynamic>> participate(String id) =>
      _map(ApiService.request(method: 'POST', path: '/community/campaigns/' + id + '/participate', body: const {}));

  static Future<Map<String, dynamic>> submitProof(String id, Map<String, dynamic> body) =>
      _map(ApiService.request(method: 'POST', path: '/community/campaigns/' + id + '/submissions', body: body));

  static Future<Map<String, dynamic>> myCampaigns() =>
      _map(ApiService.request(method: 'GET', path: '/community/my-campaigns'));

  static Future<Map<String, dynamic>> disputeSubmission(String submissionId, String reason) =>
      _map(ApiService.request(method: 'POST', path: '/community/submissions/' + submissionId + '/dispute', body: {'reason': reason}));

  // --- Business Campaign Manager ---
  static Future<Map<String, dynamic>> businessDashboard() =>
      _map(ApiService.request(method: 'GET', path: '/business/campaigns'));

  static Future<Map<String, dynamic>> createBusinessCampaign(Map<String, dynamic> body) =>
      _map(ApiService.request(method: 'POST', path: '/business/campaigns', body: body));

  static Future<Map<String, dynamic>> submitBusinessCampaignForReview(String id) =>
      _map(ApiService.request(method: 'POST', path: '/business/campaigns/' + id + '/submit-review', body: const {}));

  static Future<Map<String, dynamic>> fundBusinessCampaign(String id, String idempotencyKey) =>
      _map(ApiService.request(method: 'POST', path: '/business/campaigns/' + id + '/fund', body: {'idempotency_key': idempotencyKey}));

  static Future<Map<String, dynamic>> pauseBusinessCampaign(String id) =>
      _map(ApiService.request(method: 'POST', path: '/business/campaigns/' + id + '/pause', body: const {}));

  static Future<Map<String, dynamic>> cancelBusinessCampaign(String id) =>
      _map(ApiService.request(method: 'POST', path: '/business/campaigns/' + id + '/cancel', body: const {}));

  static Future<Map<String, dynamic>> listBusinessSubmissions(String id) =>
      _map(ApiService.request(method: 'GET', path: '/business/campaigns/' + id + '/submissions'));

  static Future<Map<String, dynamic>> reviewBusinessSubmission(String campaignId, String submissionId, {required String decision, String? reason}) =>
      _map(ApiService.request(method: 'POST', path: '/business/campaigns/' + campaignId + '/submissions/' + submissionId + '/review', body: {
        'decision': decision,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      }));

  // --- FAM Rewards & Conversion ---
  static Future<Map<String, dynamic>> getFamRewards() =>
      _map(ApiService.request(method: 'GET', path: '/community/fam/rewards'));

  static Future<Map<String, dynamic>> getConversionQuote(double famAmount) =>
      _map(ApiService.request(method: 'GET', path: '/community/fam/conversion-quote?fam_amount=' + famAmount.toString()));

  static Future<Map<String, dynamic>> executeConversion({
    required String quoteId,
    required String idempotencyKey,
    required bool confirmed,
  }) =>
      _map(ApiService.request(method: 'POST', path: '/community/fam/conversions', body: {
        'quote_id': quoteId,
        'idempotency_key': idempotencyKey,
        'confirmed': confirmed,
      }));

  static Future<Map<String, dynamic>> listConversions() =>
      _map(ApiService.request(method: 'GET', path: '/community/fam/conversions'));
}