import '/backend/services/api_service.dart';

/// UI states for the Didit KYB (business verification) step.
enum KybUiState { notStarted, pending, inReview, verified, declined, actionNeeded }

/// Maps the backend's normalised Didit KYB status to a UI state.
/// Business KYB is Didit only. There is no manual verification option.
KybUiState kybStateFor(String? status) {
  switch (status) {
    case 'approved':
      return KybUiState.verified;
    case 'declined':
      return KybUiState.declined;
    case 'in_review':
      return KybUiState.inReview;
    case 'resubmitted':
      return KybUiState.actionNeeded;
    case 'not_started':
    case 'in_progress':
    case 'awaiting_user':
      return KybUiState.pending;
    default:
      // none, abandoned, expired, kyb_expired, unknown → may (re)start.
      return KybUiState.notStarted;
  }
}

String kybTitle(KybUiState s) => const {
      KybUiState.notStarted: 'Verify your business',
      KybUiState.pending: 'Verification in progress',
      KybUiState.inReview: 'Verification under review',
      KybUiState.verified: 'Business verified',
      KybUiState.declined: 'Verification declined',
      KybUiState.actionNeeded: 'More information needed',
    }[s]!;

String kybBody(KybUiState s) => const {
      KybUiState.notStarted:
          'FARM verifies your company registry, officers, shareholders, beneficial owners, and compliance checks automatically. It opens in your browser.',
      KybUiState.pending:
          'Finish the verification steps in your browser. When you are done, come back and tap Refresh.',
      KybUiState.inReview:
          'Your business verification is under review. Refresh when you come back.',
      KybUiState.verified:
          'Your business is verified. You can submit the application.',
      KybUiState.declined:
          'We could not verify your business. Open verification again and check your company details.',
      KybUiState.actionNeeded:
          'More information is needed. Open verification again to resubmit.',
    }[s]!;

/// Whether the owner may start (or restart) a Didit KYB session.
bool kybCanStart(KybUiState s) =>
    s == KybUiState.notStarted ||
    s == KybUiState.pending ||
    s == KybUiState.declined ||
    s == KybUiState.actionNeeded;

String kybStartLabel(KybUiState s) =>
    s == KybUiState.notStarted ? 'Verify Business' : 'Open Verification Again';

/// Submit is allowed only after Didit has been started or completed.
bool kybAllowsApplicationSubmit(KybUiState s) =>
    s == KybUiState.pending ||
    s == KybUiState.inReview ||
    s == KybUiState.verified ||
    s == KybUiState.actionNeeded;

const kybDiditRequiredMessage =
    'Complete business verification before submitting.';

/// Friendly message for errors when starting KYB.
String kybErrorMessage(Object error) {
  if (error is ApiServiceException) {
    if (error.statusCode == 503) {
      return 'Business verification is temporarily unavailable. Please try again later.';
    }
    if (error.statusCode == 409) return error.message;
    if (error.statusCode == 429) {
      return 'Too many attempts. Please wait a minute and try again.';
    }
    if (error.statusCode >= 500) {
      return 'Could not reach the verification provider. Please try again.';
    }
    return error.message;
  }
  return 'Could not start business verification. Please try again.';
}

/// Summary rows for the admin review screen from the stored Didit result.
/// Missing data is shown as "—"; nothing is invented.
Map<String, String> kybAdminSummary(Map<String, dynamic>? kyb) {
  if (kyb == null) return const {'Business KYB': 'Not started'};
  String s(Object? v) => (v == null || '$v'.isEmpty) ? '—' : '$v';
  final result = kyb['result'] is Map
      ? Map<String, dynamic>.from(kyb['result'] as Map)
      : <String, dynamic>{};
  final decision = result['decision'] is Map
      ? Map<String, dynamic>.from(result['decision'] as Map)
      : <String, dynamic>{};
  String count(String key) {
    final v = decision[key];
    return v is List ? '${v.length}' : '—';
  }

  String featureStatus(String key) {
    final v = decision[key];
    if (v is! List || v.isEmpty) return '—';
    final statuses = v
        .whereType<Map>()
        .map((e) => e['status']?.toString())
        .whereType<String>()
        .toSet();
    return statuses.isEmpty ? '${v.length} item(s)' : statuses.join(', ');
  }

  return {
    'KYB status': s(kyb['status']),
    'Verification entity status': s(kyb['entity_status']),
    'Session ID': s(kyb['session_id']),
    'Last update': s(kyb['updated_at']),
    'Registry checks': featureStatus('registry_checks'),
    'Key people checks': featureStatus('key_people_checks'),
    'AML screenings': featureStatus('aml_screenings'),
    'Documents': count('document_verifications'),
  };
}
