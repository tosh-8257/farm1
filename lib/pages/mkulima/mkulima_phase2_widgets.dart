import 'package:flutter/material.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';

/// Maps backend agent icon names to crisp Material icons.
IconData mkulimaAgentIcon(String? name) {
  switch (name) {
    case 'search':
      return Icons.search_rounded;
    case 'business_center':
      return Icons.business_center_outlined;
    case 'account_balance':
      return Icons.account_balance_outlined;
    case 'campaign':
      return Icons.campaign_outlined;
    case 'code':
      return Icons.code_rounded;
    case 'apps':
      return Icons.apps_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_outlined;
    case 'flight_takeoff':
      return Icons.flight_takeoff_rounded;
    case 'description':
      return Icons.description_outlined;
    case 'image':
      return Icons.image_outlined;
    case 'videocam':
      return Icons.videocam_outlined;
    case 'mic':
      return Icons.mic_none_rounded;
    case 'computer':
      return Icons.computer_rounded;
    case 'auto_awesome':
      return Icons.auto_awesome_rounded;
    case 'support_agent':
      return Icons.support_agent_rounded;
    default:
      return Icons.smart_toy_outlined;
  }
}

/// Removable curved-glass mention chip displayed inside the prompt composer.
class MkulimaAgentMention extends StatelessWidget {
  const MkulimaAgentMention({
    super.key,
    required this.slug,
    required this.name,
    this.icon,
    this.onRemove,
  });

  final String slug;
  final String name;
  final String? icon;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(mkulimaAgentIcon(icon), size: 14, color: gold),
          const SizedBox(width: 5),
          Text(
            '@$slug',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fgColor(context),
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.close_rounded, size: 14, color: gold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Curved-glass @mention autocomplete selector showing built-in & custom agents.
class MkulimaMentionSelector extends StatelessWidget {
  const MkulimaMentionSelector({
    super.key,
    required this.agents,
    required this.selectedIds,
    required this.onSelect,
    this.onDismiss,
  });

  final List<Map<String, dynamic>> agents;
  final Set<String> selectedIds;
  final ValueChanged<Map<String, dynamic>> onSelect;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    final isDark = FarmGlass.isDark(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      constraints: const BoxConstraints(maxHeight: 240),
      decoration: FarmGlass.panel(
        context,
        fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
        r: 22,
        emphasis: true,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
            child: Row(
              children: [
                const Icon(Icons.alternate_email_rounded,
                    size: 16, color: gold),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tag one or more Mkulima agents',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fgColor(context),
                    ),
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded,
                        size: 16, color: mutedColor(context)),
                    onPressed: onDismiss,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: agents.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'No matching agents found',
                      style: TextStyle(color: mutedColor(context), fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: agents.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final agent = agents[idx];
                      final id = agent['id']?.toString() ?? '';
                      final slug = agent['slug']?.toString() ?? '';
                      final name = agent['name']?.toString() ?? 'Agent';
                      final desc = agent['description']?.toString() ?? '';
                      final icon = agent['icon']?.toString();
                      final available = agent['is_available'] != false;
                      final isBuiltIn = agent['is_built_in'] == true;
                      final isSelected = selectedIds.contains(id);

                      return ListTile(
                        dense: true,
                        enabled: available,
                        leading: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            mkulimaAgentIcon(icon),
                            size: 18,
                            color: available ? gold : mutedColor(ctx),
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: fgColor(ctx),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '@$slug',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: gold,
                              ),
                            ),
                            if (!isBuiltIn) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: gold.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Custom',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: gold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          desc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(fontSize: 11.5, color: mutedColor(ctx)),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: available
                                    ? const Color(0xFF22C55E)
                                    : Colors.grey,
                              ),
                            ),
                            if (isSelected) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.check_circle_rounded,
                                  size: 16, color: gold),
                            ],
                          ],
                        ),
                        onTap: available ? () => onSelect(agent) : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Status badge for a Mkulima agent task.
class MkulimaTaskStatus extends StatelessWidget {
  const MkulimaTaskStatus({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status) {
      case 'running':
        color = const Color(0xFFD4AF37);
        label = 'Running';
        break;
      case 'queued':
        color = const Color(0xFF38BDF8);
        label = 'Queued';
        break;
      case 'completed':
        color = const Color(0xFF22C55E);
        label = 'Completed';
        break;
      case 'failed':
        color = const Color(0xFFEF4444);
        label = 'Failed';
        break;
      case 'canceled':
        color = Colors.grey;
        label = 'Canceled';
        break;
      default:
        color = Colors.grey;
        label = status;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Curved-glass live task card with progress bar, Cancel, and Retry/Continue controls.
class MkulimaTaskProgress extends StatelessWidget {
  const MkulimaTaskProgress({
    super.key,
    required this.task,
    this.onCancel,
    this.onRetry,
  });

  final Map<String, dynamic> task;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    final isDark = FarmGlass.isDark(context);
    final status = task['status']?.toString() ?? 'queued';
    final progress = ((task['progress'] as num?)?.toDouble() ?? 0.0)
        .clamp(0.0, 100.0);
    final agentName = task['agent_name']?.toString() ?? 'Mkulima Agent';
    final agentSlug = task['agent_slug']?.toString() ?? '';
    final statusMsg = task['status_message']?.toString() ??
        task['error_message']?.toString() ??
        '';
    final isActive = status == 'queued' || status == 'running';
    final canRetry = status == 'failed' || status == 'canceled';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: FarmGlass.panel(
        context,
        fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
        r: 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, size: 16, color: gold),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  agentSlug.isNotEmpty
                      ? '$agentName (@$agentSlug)'
                      : agentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: fgColor(context),
                  ),
                ),
              ),
              MkulimaTaskStatus(status: status),
            ],
          ),
          if (statusMsg.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              statusMsg,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: mutedColor(context)),
            ),
          ],
          if (isActive) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress > 0 ? progress / 100.0 : null,
                minHeight: 4,
                backgroundColor: gold.withValues(alpha: 0.15),
                valueColor: const AlwaysStoppedAnimation<Color>(gold),
              ),
            ),
          ],
          if (isActive && onCancel != null || canRetry && onRetry != null) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (isActive && onCancel != null)
                  TextButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.stop_circle_outlined, size: 15),
                    label: const Text('Cancel'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                if (canRetry && onRetry != null)
                  TextButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: const Text('Retry'),
                    style: TextButton.styleFrom(
                      foregroundColor: gold,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Curved-glass agent-attributed response bubble.
class MkulimaAgentResponse extends StatelessWidget {
  const MkulimaAgentResponse({
    super.key,
    required this.agentName,
    required this.agentSlug,
    required this.content,
    this.agentIcon,
    this.receiptLabel,
    this.onTapReceipt,
  });

  final String agentName;
  final String agentSlug;
  final String? agentIcon;
  final String content;
  final String? receiptLabel;
  final VoidCallback? onTapReceipt;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    final isDark = FarmGlass.isDark(context);

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: FarmGlass.panel(
          context,
          fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
          r: 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: gold.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(mkulimaAgentIcon(agentIcon),
                        size: 13, color: gold),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    agentName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: gold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '@$agentSlug',
                    style: TextStyle(
                      fontSize: 11,
                      color: mutedColor(context),
                    ),
                  ),
                ],
              ),
            ),
            SelectableText(
              content,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.45,
                color: fgColor(context),
              ),
            ),
            if (receiptLabel != null && receiptLabel!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: InkWell(
                  onTap: onTapReceipt,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: gold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: gold.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.receipt_long_outlined,
                            size: 12, color: gold),
                        const SizedBox(width: 5),
                        Text(
                          receiptLabel!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: mutedColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
