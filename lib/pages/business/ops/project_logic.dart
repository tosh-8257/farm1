/// A project can be saved as a draft once the name is present. The server
/// still checks every field again.
bool projectIsFilled(Map<dynamic, dynamic> project) {
  final name = '${project['project_name'] ?? ''}'.trim();
  final target = num.tryParse('${project['target_amount'] ?? ''}') ?? 0;
  final summary = '${project['summary'] ?? ''}'.trim();
  final description = '${project['description'] ?? ''}'.trim();
  return name.length >= 3 && target > 0 && (summary.isNotEmpty || description.isNotEmpty);
}

const submitForTokenizationLabel = 'Submit for tokenization';

/// Owners can discard only their own draft. Submitted and later states stay.
bool projectCanDiscard(String status) => status == 'draft';

/// The drafts in a project list that the owner could clear.
List<Map<String, dynamic>> draftProjects(List<Map<String, dynamic>> projects) =>
    projects.where((p) => projectCanDiscard('${p['status'] ?? ''}')).toList();

/// Message after "Clear drafts": how many went, and why any stayed.
String clearDraftsResult(Map<dynamic, dynamic> r) {
  final cleared = int.tryParse('${r['cleared'] ?? 0}') ?? 0;
  final skipped = ((r['skipped'] as List?) ?? const []).length;
  final head = cleared == 0
      ? 'No drafts cleared'
      : cleared == 1
          ? '1 draft cleared'
          : '$cleared drafts cleared';
  if (skipped == 0) return head;
  return '$head. $skipped kept because ${skipped == 1 ? 'it is' : 'they are'} linked to funds, investments or a token.';
}

/// Rejected and cancelled projects end there; the owner copies them into a
/// new draft to try again.
bool projectCanCopy(String status) => status == 'rejected' || status == 'cancelled';

/// One step of the owner's progress tracker (from the API's `track`).
class ProjectTrackStep {
  const ProjectTrackStep(this.label, this.state);
  final String label;
  /// done | current | todo
  final String state;
}

const _trackOrder = ['draft', 'submitted', 'approved', 'listed', 'funded', 'closed'];
const _trackLabels = {
  'draft': 'Draft',
  'submitted': 'Under review',
  'approved': 'Approved',
  'listed': 'Listed',
  'funded': 'Funded',
  'closed': 'Round closed',
};

/// Steps from the server's `track`, or worked out from the status for an
/// older backend. Rejected / cancelled / discarded leave every step todo.
List<ProjectTrackStep> projectTrackSteps(Map<dynamic, dynamic> project) {
  final track = project['track'];
  if (track is Map && track['steps'] is List) {
    return (track['steps'] as List)
        .whereType<Map>()
        .map((s) => ProjectTrackStep('${s['label']}', '${s['state']}'))
        .toList();
  }
  var status = '${project['status'] ?? 'draft'}';
  if (status == 'open') status = 'listed';
  final at = status == 'more_info_required' ? 1 : _trackOrder.indexOf(status);
  return [
    for (var i = 0; i < _trackOrder.length; i++)
      ProjectTrackStep(
        i == 1 && status == 'more_info_required' ? 'More info needed' : _trackLabels[_trackOrder[i]]!,
        at < 0
            ? 'todo'
            : i < at || (status == 'closed' && i == at)
                ? 'done'
                : i == at
                    ? 'current'
                    : 'todo',
      ),
  ];
}

/// What the owner sees under the status: the server's next step, or a
/// plain explanation for every status (never "Draft" for a funded project).
String projectNextStep(Map<dynamic, dynamic> project) {
  final track = project['track'];
  if (track is Map && '${track['next_step'] ?? ''}'.trim().isNotEmpty) {
    return '${track['next_step']}';
  }
  final reason = '${project['review_notes'] ?? ''}'.trim();
  switch ('${project['status'] ?? ''}') {
    case '':
    case 'draft':
      return 'Draft. Finish every step, then submit for review. Tokenization is the last action.';
    case 'more_info_required':
      return reason.isEmpty
          ? 'FARM needs more information. Edit the project and submit it again.'
          : 'FARM needs more information: $reason. Edit the project and submit it again.';
    case 'submitted':
    case 'under_review':
    case 'in_review':
      return 'FARM is reviewing this project before it can be listed.';
    case 'approved':
      return 'Approved. FARM lists it on the marketplace next.';
    case 'listed':
    case 'open':
      return 'Open for investment. Post updates to keep investors informed.';
    case 'funded':
      return 'Target reached. FARM closes the round, then you request milestone releases.';
    case 'closed':
      return 'Round closed. Request each milestone release with evidence of progress.';
    case 'rejected':
      return reason.isEmpty
          ? 'Rejected. Copy it into a new draft to fix and resubmit.'
          : 'Rejected: $reason. Copy it into a new draft to fix and resubmit.';
    case 'cancelled':
      return 'Cancelled. Investors were refunded their share of held funds and the consolidation reserve.';
    case 'discarded':
      return 'Discarded draft.';
    default:
      return '';
  }
}

/// Server field names from `track.missing` in plain words.
String projectGapLabel(String gap) {
  if (gap.startsWith('document:')) {
    final k = gap.substring(9);
    return 'Document: ${k.replaceAll('_', ' ')}';
  }
  return gap.replaceAll('_', ' ');
}

/// The application is complete when the server would accept a review submit:
/// narrative, funding, milestones that add up, and the required documents.
bool projectApplicationComplete(Map<dynamic, dynamic> project) {
  if (!projectIsFilled(project)) return false;
  bool text(String key) => '${project[key] ?? ''}'.trim().isNotEmpty;
  if (!text('description') ||
      !text('use_of_funds') ||
      !text('risk_factors') ||
      !text('location') ||
      !text('sector') ||
      !text('instrument_type')) {
    return false;
  }
  final target = num.tryParse('${project['target_amount'] ?? ''}') ?? 0;
  final minimum = num.tryParse('${project['minimum_investment'] ?? ''}') ?? 0;
  if (minimum <= 0 || minimum > target) return false;
  final maxRaw = '${project['maximum_investment'] ?? ''}'.trim();
  if (maxRaw.isNotEmpty) {
    final maximum = num.tryParse(maxRaw) ?? 0;
    if (maximum < minimum) return false;
  }
  final milestones = ((project['milestones'] as List?) ?? const []).whereType<Map>().toList();
  if (milestones.isEmpty) return false;
  final sum = milestones.fold<num>(0, (total, row) => total + (num.tryParse('${row['amount']}') ?? 0));
  if ((sum - target).abs() > 0.005) return false;
  final required = ((project['required_documents'] as List?) ?? const ['business_plan', 'financial_statements'])
      .map((kind) => '$kind')
      .where((kind) => kind.isNotEmpty)
      .toSet();
  final have = ((project['documents'] as List?) ?? const [])
      .whereType<Map>()
      .map((doc) => '${doc['kind']}')
      .toSet();
  return required.every(have.contains);
}

/// An uploaded cover wins. A website typed into the cover field is not sent
/// as the photo, so the upload still saves.
String? coverUrlForSave({required String typed, String? uploaded}) {
  final photo = (uploaded ?? '').trim();
  final text = typed.trim();
  if (photo.isNotEmpty &&
      _httpsImage(photo) &&
      (text.isEmpty || text == photo || !_httpsImage(text))) {
    return photo;
  }
  if (_httpsImage(text)) return text;
  return null;
}

bool looksLikeCoverImage(String url) => _httpsImage(url.trim());

bool _httpsImage(String url) {
  if (!url.toLowerCase().startsWith('https://')) return false;
  final path = url.toLowerCase().split('?').first;
  return path.endsWith('.jpg') ||
      path.endsWith('.jpeg') ||
      path.endsWith('.png') ||
      path.endsWith('.webp') ||
      path.contains('cloudinary') ||
      path.contains('/image/upload/');
}

/// Follows the backend flag. A missing flag does not block Mainnet.
/// An explicit false does.
bool backendAllowsTokenization(Map<dynamic, dynamic> status, {required bool funded}) {
  final enabled = status.containsKey('enabled') ? status['enabled'] == true : null;
  final onInvest = status.containsKey('on_invest_enabled') ? status['on_invest_enabled'] == true : null;
  if (funded) return enabled != false;
  if (onInvest == true || enabled == true) return true;
  if (onInvest == null && enabled == null) return true;
  return false;
}

String tokenizationTitle(Map<dynamic, dynamic> status) {
  final raw = '${status['network'] ?? status['algorand_network'] ?? ''}'.toLowerCase();
  if (raw.contains('test')) return 'Tokenization (Algorand TestNet)';
  return 'Tokenization (Algorand Mainnet)';
}

/// Submit for tokenization only after a complete application (or a funded
/// project) and only when the backend flag allows it.
bool showTokenizationSubmit({
  required String projectStatus,
  required bool applicationComplete,
  required Map<dynamic, dynamic> tokenization,
}) {
  final funded = projectStatus == 'funded' || projectStatus == 'closed';
  if (funded) {
    return backendAllowsTokenization(tokenization, funded: true);
  }
  const ready = {'', 'draft', 'more_info_required', 'approved'};
  if (!ready.contains(projectStatus)) return false;
  if (!applicationComplete) return false;
  return backendAllowsTokenization(tokenization, funded: false);
}

/// What the business sees. `submitted` is not the same as `under review`.
String projectLifecycleLabel(String status) {
  switch (status) {
    case '':
    case 'draft':
      return 'Draft';
    case 'submitted':
      return 'Submitted';
    case 'under_review':
    case 'in_review':
      return 'Under review';
    case 'approved':
      return 'Approved';
    case 'listed':
      return 'Listed';
    case 'rejected':
      return 'Rejected';
    case 'more_info_required':
      return 'More info needed';
    case 'discarded':
      return 'Discarded';
    default:
      return status.replaceAll('_', ' ');
  }
}


/// Admin review actions per project status (the server enforces the same
/// table). Reject and request-info need a reason.
const adminProjectActions = <String, List<String>>{
  'submitted': ['request_info', 'approve', 'reject'],
  'more_info_required': ['reject'],
  'approved': ['list', 'reject', 'cancel'],
  'listed': ['unlist', 'close', 'cancel'],
  'open': ['unlist', 'close', 'cancel'],
  'funded': ['close', 'cancel'],
};
const adminProjectActionLabels = {
  'request_info': 'Request info',
  'approve': 'Approve',
  'reject': 'Reject',
  'list': 'List on marketplace',
  'unlist': 'Unlist',
  'close': 'Close round',
  'cancel': 'Cancel & refund',
};
bool adminActionNeedsReason(String action) => action == 'request_info' || action == 'reject' || action == 'cancel';

/// Consolidation reserve still held for a project (15% taken at round close).
double consolidationReserveLeft(Map<dynamic, dynamic> p) {
  double n(String k) => double.tryParse('${p[k] ?? 0}') ?? 0;
  final left = n('consolidation_fee') - n('consolidation_refunded') - n('consolidation_released') - n('consolidation_bought_back');
  return left > 0 ? left : 0;
}

/// Admin can refund the reserve for a loss, or release it to FARM, once the
/// round has closed and while some reserve is left.
bool adminCanSettleReserve(Map<dynamic, dynamic> p) =>
    '${p['consolidation_fee_at'] ?? ''}'.isNotEmpty &&
    ['funded', 'closed'].contains('${p['status']}') &&
    consolidationReserveLeft(p) > 0.005;
