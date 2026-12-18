import 'package:flutter/material.dart';
import '/core/app_theme.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import 'mkulima_phase2_widgets.dart';
import '/pages/depositpage/depositpage_widget.dart';

/// Champagne-gold obsidian emblem for Mkulima AI.
class MkulimaLogo extends StatelessWidget {
  const MkulimaLogo({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE8D5A6), Color(0xFFD4AF37)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(
          Icons.auto_awesome_rounded,
          color: FarmGlass.obsidian,
          size: size * 0.56,
        ),
      );
}

/// Compact curved-glass wallet & Mkulima Usage Fees indicator.
class MkulimaUsageIndicator extends StatelessWidget {
  const MkulimaUsageIndicator({
    super.key,
    required this.availableBalanceFarm,
    this.todayUsageFarm,
    this.onTap,
  });

  final double? availableBalanceFarm;
  final double? todayUsageFarm;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final balText = availableBalanceFarm == null
        ? 'Wallet --'
        : 'KSh ${availableBalanceFarm!.toStringAsFixed(2)}';
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: FarmGlass.panel(
          context,
          fallback: Colors.white,
          r: 20,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.account_balance_wallet_outlined,
              size: 15,
              color: Color(0xFFD4AF37),
            ),
            const SizedBox(width: 6),
            Text(
              balText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: fgColor(context),
              ),
            ),
            if (todayUsageFarm != null && todayUsageFarm! > 0) ...[
              const SizedBox(width: 6),
              Text(
                '· Today KSh ${todayUsageFarm!.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 11,
                  color: mutedColor(context),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Curved-glass message bubble for Mkulima chat.
class MkulimaMessageBubble extends StatelessWidget {
  const MkulimaMessageBubble({
    super.key,
    required this.role,
    required this.content,
    this.isStreaming = false,
    this.receiptLabel,
    this.onTapReceipt,
  });

  final String role;
  final String content;
  final bool isStreaming;
  final String? receiptLabel;
  final VoidCallback? onTapReceipt;

  @override
  Widget build(BuildContext context) {
    final isUser = role == 'user';
    final isDark = FarmGlass.isDark(context);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: isUser
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFD4AF37), Color(0xFFB89226)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              )
            : FarmGlass.panel(
                context,
                fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
                r: 20,
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MkulimaLogo(size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Mkulima',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFD4AF37),
                        letterSpacing: 0.4,
                      ),
                    ),
                    if (isStreaming) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: Color(0xFFD4AF37),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            SelectableText(
              content.isEmpty && isStreaming ? 'Thinking...' : content,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.45,
                color: isUser ? FarmGlass.obsidian : fgColor(context),
                fontWeight: isUser ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            if (!isUser && receiptLabel != null && receiptLabel!.isNotEmpty)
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
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.receipt_long_outlined,
                          size: 12,
                          color: Color(0xFFD4AF37),
                        ),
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

/// Curved-glass prompt composer that stays ALWAYS unlocked while tasks are running.
class MkulimaPromptComposer extends StatelessWidget {
  const MkulimaPromptComposer({
    super.key,
    required this.controller,
    required this.onSend,
    this.isSending = false,
    this.selectedAgents = const [],
    this.onRemoveAgent,
    this.onChanged,
    this.activeTaskCount = 0,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isSending;
  final List<Map<String, dynamic>> selectedAgents;
  final ValueChanged<String>? onRemoveAgent;
  final ValueChanged<String>? onChanged;
  final int activeTaskCount;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: FarmGlass.panel(
              context,
              fallback: Colors.white,
              r: 26,
              emphasis: true,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selectedAgents.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final a in selectedAgents)
                        MkulimaAgentMention(
                          slug: a['slug']?.toString() ?? '',
                          name: a['name']?.toString() ?? 'Agent',
                          icon: a['icon']?.toString(),
                          onRemove: onRemoveAgent == null
                              ? null
                              : () =>
                                  onRemoveAgent!(a['id']?.toString() ?? ''),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        enabled: true,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onChanged: onChanged,
                        onSubmitted: (_) => onSend(),
                        style: TextStyle(color: fgColor(context), fontSize: 15),
                        decoration: InputDecoration(
                          hintText: activeTaskCount > 0
                              ? 'Keep chatting while $activeTaskCount task(s) run... (type @ for agents)'
                              : 'Ask Mkulima anything... (type @ to tag agents)',
                          hintStyle: TextStyle(color: mutedColor(context)),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onSend,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFD4AF37),
                        ),
                        child: const Icon(
                          Icons.arrow_upward_rounded,
                          color: FarmGlass.obsidian,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

/// Customer-facing Mkulima Usage Fees receipt card/sheet.
/// Strictly displays ONLY "Mkulima Usage Fees" — never provider cost or markup.
class MkulimaUsageReceipt extends StatelessWidget {
  const MkulimaUsageReceipt({super.key, required this.receipt});
  final Map<String, dynamic> receipt;

  static void showSheet(BuildContext context, Map<String, dynamic> receipt) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        decoration: FarmGlass.panel(
          ctx,
          fallback: Colors.white,
          r: 24,
          emphasis: true,
        ),
        child: SafeArea(
          top: false,
          child: MkulimaUsageReceipt(receipt: receipt),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final amount = (receipt['amount_farm'] as num?)?.toDouble() ?? 0.0;
    final label = receipt['display_label']?.toString() ??
        'Mkulima Usage Fees — KSh ${amount.toStringAsFixed(2)}';
    final status = receipt['status']?.toString() ?? 'settled';
    final refundStatus = receipt['refund_status']?.toString() ?? 'none';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const MkulimaLogo(size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mkulima Usage Fees',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: fgColor(context),
                    ),
                  ),
                  Text(
                    receipt['receipt_number']?.toString() ?? '',
                    style: TextStyle(fontSize: 12, color: mutedColor(context)),
                  ),
                ],
              ),
            ),
            StatusChip(
              status == 'refunded' ? 'Refunded' : 'Completed',
              filled: status != 'refunded',
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        KeyValue('Description', 'Mkulima Usage Fees'),
        KeyValue('Total charged', 'KSh ${amount.toStringAsFixed(2)}'),
        KeyValue('Summary', label),
        KeyValue('Payment source', 'FARM Wallet'),
        if (refundStatus != 'none')
          KeyValue(
            'Refunded',
            'KSh ${((receipt['refunded_amount_farm'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
          ),
        KeyValue('Date', shortDate(receipt['created_at'])),
      ],
    );
  }
}

/// Clear dialog shown when FARM Wallet balance is zero/insufficient or a
/// user spending limit blocks a billable Mkulima operation.
class MkulimaInsufficientBalanceDialog extends StatelessWidget {
  const MkulimaInsufficientBalanceDialog({
    super.key,
    required this.message,
    this.isSpendingLimit = false,
    this.availableBalanceFarm,
    this.requiredFarm,
    this.onTopUp,
    this.onManageLimits,
  });

  final String message;
  final bool isSpendingLimit;
  final double? availableBalanceFarm;
  final double? requiredFarm;
  final VoidCallback? onTopUp;
  final VoidCallback? onManageLimits;

  static Future<void> show(
    BuildContext context, {
    required String message,
    bool isSpendingLimit = false,
    double? availableBalanceFarm,
    double? requiredFarm,
    VoidCallback? onManageLimits,
  }) =>
      showDialog<void>(
        context: context,
        builder: (ctx) => MkulimaInsufficientBalanceDialog(
          message: message,
          isSpendingLimit: isSpendingLimit,
          availableBalanceFarm: availableBalanceFarm,
          requiredFarm: requiredFarm,
          onManageLimits: onManageLimits,
        ),
      );

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: FarmGlass.panel(
            context,
            fallback: Colors.white,
            r: 24,
            emphasis: true,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.16),
                    ),
                    child: Icon(
                      isSpendingLimit
                          ? Icons.tune_rounded
                          : Icons.account_balance_wallet_outlined,
                      color: const Color(0xFFD4AF37),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isSpendingLimit
                          ? 'Spending Limit Reached'
                          : 'Top Up FARM Wallet',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: fgColor(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: mutedColor(context),
                ),
              ),
              if (availableBalanceFarm != null || requiredFarm != null) ...[
                const SizedBox(height: 14),
                if (availableBalanceFarm != null)
                  KeyValue(
                    'Available balance',
                    'KSh ${availableBalanceFarm!.toStringAsFixed(2)}',
                  ),
                if (requiredFarm != null)
                  KeyValue(
                    'Minimum needed',
                    'KSh ${requiredFarm!.toStringAsFixed(2)}',
                  ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Close',
                      style: TextStyle(color: mutedColor(context)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isSpendingLimit && onManageLimits != null)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                        foregroundColor: FarmGlass.obsidian,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onManageLimits!();
                      },
                      child: const Text('Adjust Limits'),
                    )
                  else
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: FarmGlass.obsidian,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        if (onTopUp != null) {
                          onTopUp!();
                        } else {
                          pushPage(context, const DepositpageWidget());
                        }
                      },
                      child: const Text('Top up FARM Wallet'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
}
