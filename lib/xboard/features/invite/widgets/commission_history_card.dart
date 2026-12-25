import 'package:prism_ui/loading.dart' show ActivityIndicator;
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' show AppShape;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/xboard/features/invite/providers/invite_provider.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/withdraw_dialog.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/commission_history_dialog.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:fl_clash/xboard/icons/xboard_glyphs.dart';
import 'package:prism_ui/shape.dart';

class CommissionHistoryCard extends ConsumerWidget {
  const CommissionHistoryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inviteState = ref.watch(inviteProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  xboardL10n.commissionHistory,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (inviteState.totalCommission > 0)
                  TextButton.icon(
                    onPressed: () => _showWithdrawDialog(context),
                    icon: const GlyphIcon(XBoardGlyphs.creditCard),
                    label: Text(xboardL10n.withdraw),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (inviteState.commissionHistory.isEmpty)
              Center(
                child: Column(
                  children: [
                    GlyphIcon(
                      XBoardGlyphs.history,
                      size: 48,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withOpacity(0.4),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      xboardL10n.noCommissionRecord,
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...inviteState.commissionHistory
                  .take(5)
                  .map(
                    (commission) => _buildCommissionItem(context, commission),
                  ),
            if (inviteState.commissionHistory.length >= 5)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton.icon(
                    onPressed: () => _showCommissionHistoryDialog(context),
                    icon: const GlyphIcon(XBoardGlyphs.history),
                    label: Text(xboardL10n.viewHistory),
                  ),
                  if (inviteState.commissionHistory.length >= 5)
                    TextButton.icon(
                      onPressed: () => ref
                          .read(inviteProvider.notifier)
                          .loadNextHistoryPage(),
                      icon: inviteState.isLoadingHistory
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: ActivityIndicator(),
                            )
                          : const GlyphIcon(AppGlyphs.refresh),
                      label: Text(
                        inviteState.isLoadingHistory
                            ? appLocalizations.loading
                            : xboardL10n.loadMore,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommissionItem(
    BuildContext context,
    DomainCommission commission,
  ) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: AppShape.sm.copyWith(
          side: BorderSide(color: theme.colorScheme.outline.withOpacity(0.3)),
        ),
      ),
      child: Row(
        children: [
          GlyphIcon(
            XBoardGlyphs.coin,
            color: theme.colorScheme.primary,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¥${commission.amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  xboardL10n.orderNumber(commission.tradeNo),
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${commission.createdAt.year}-${commission.createdAt.month.toString().padLeft(2, '0')}-${commission.createdAt.day.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showWithdrawDialog(BuildContext context) {
    showDialog(context: context, builder: (context) => const WithdrawDialog());
  }

  void _showCommissionHistoryDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const CommissionHistoryDialog(),
    );
  }
}
