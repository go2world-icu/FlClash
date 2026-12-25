import 'package:prism_ui/loading.dart' show ActivityIndicator;
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' show AppShape;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/xboard/features/invite/providers/invite_provider.dart';
import 'package:prism_ui/inherited.dart' show sheetScrollController;
import 'package:prism_ui/prism_list.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:fl_clash/xboard/icons/xboard_glyphs.dart';

class CommissionHistoryDialog extends ConsumerStatefulWidget {
  const CommissionHistoryDialog({super.key});

  @override
  ConsumerState<CommissionHistoryDialog> createState() =>
      _CommissionHistoryDialogState();
}

class _CommissionHistoryDialogState
    extends ConsumerState<CommissionHistoryDialog> {
  // The dialog is a stacked bottom sheet, so the controller has to hand an
  // unconsumed drag back to it.
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = sheetScrollController(context);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final inviteState = ref.read(inviteProvider);
      if (inviteState.hasMoreHistory && !inviteState.isLoadingHistory) {
        ref.read(inviteProvider.notifier).loadNextHistoryPage();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inviteState = ref.watch(inviteProvider);

    return AlertDialog(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(xboardL10n.commissionHistory),
          IconButton(
            onPressed: () =>
                ref.read(inviteProvider.notifier).refreshCommissionHistory(),
            icon: const GlyphIcon(AppGlyphs.refresh),
            tooltip: xboardL10n.refresh,
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    xboardL10n.totalRecords(
                      inviteState.commissionHistory.length,
                    ),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  Text(
                    xboardL10n.pageNumber(inviteState.currentHistoryPage),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: inviteState.commissionHistory.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const GlyphIcon(
                            XBoardGlyphs.history,
                            size: 48,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            xboardL10n.noCommissionRecord,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  : PrismListView(
                      controller: _scrollController,
                      itemCount:
                          inviteState.commissionHistory.length +
                          (inviteState.hasMoreHistory ? 1 : 0),
                      itemBuilder: (buildContext, index) {
                        if (index >= inviteState.commissionHistory.length) {
                          return Container(
                            padding: const EdgeInsets.all(16),
                            child: Center(
                              child: inviteState.isLoadingHistory
                                  ? Column(
                                      children: [
                                        const ActivityIndicator(),
                                        const SizedBox(height: 8),
                                        Text(
                                          appLocalizations.loading,
                                          style: const TextStyle(
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    )
                                  : TextButton.icon(
                                      onPressed: () => ref
                                          .read(inviteProvider.notifier)
                                          .loadNextHistoryPage(),
                                      icon: const GlyphIcon(
                                        AppGlyphs.caretDown,
                                      ),
                                      label: Text(xboardL10n.loadMore),
                                    ),
                            ),
                          );
                        }

                        final commission = inviteState.commissionHistory[index];
                        return _buildCommissionItem(commission);
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(appLocalizations.close),
        ),
      ],
    );
  }

  Widget _buildCommissionItem(DomainCommission commission) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: AppShape.sm.copyWith(
          side: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Row(
        children: [
          GlyphIcon(XBoardGlyphs.coin, color: Colors.green[600], size: 20),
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
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${commission.createdAt.year}-${commission.createdAt.month.toString().padLeft(2, '0')}-${commission.createdAt.day.toString().padLeft(2, '0')}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
