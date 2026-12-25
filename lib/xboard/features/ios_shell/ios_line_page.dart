import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/adapter/flclash_gateway.dart';
import 'package:fl_clash/xboard/icons/xboard_glyphs.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_managed_connection.dart';
import 'ios_line_country.dart';
import 'ios_member_strings.dart';
import 'member_connection.dart';
import 'member_layout.dart';

class IosLinePage extends ConsumerStatefulWidget {
  const IosLinePage({super.key});

  @override
  ConsumerState<IosLinePage> createState() => _IosLinePageState();
}

class _IosLinePageState extends ConsumerState<IosLinePage> {
  bool _changing = false;
  bool _testing = false;
  bool _tested = false;
  String _query = '';
  ({String group, String name})? _draft;

  Future<void> _testLines(List<Proxy> lines) async {
    if (_testing) return;
    setState(() {
      _testing = true;
      _tested = false;
    });
    try {
      await ref
          .read(flClashGatewayProvider)
          .testProxies(lines, iosManagedProbeUrl);
      if (mounted) setState(() => _tested = true);
    } catch (_) {
      if (mounted) _showTestFailure();
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _select(IosManagedLines lines, String proxy) async {
    if (_changing) return;
    setState(() => _changing = true);
    try {
      await ref
          .read(flClashGatewayProvider)
          .selectProxy(groupName: lines.group.name, proxyName: proxy);
      if (mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          ref.read(iosSelectedLineProvider) == proxy) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        dialogs.showBanner(
          context.iosMemberStrings.lineChangeFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  void _showTestFailure() => dialogs.showBanner(
    context.iosMemberStrings.lineTestFailed,
    level: BannerLevel.error,
  );

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(iosManagedLinesProvider);
    final connected = ref.watch(memberConnectionStatusProvider) == 'connected';
    final options = lines?.options ?? const <Proxy>[];
    final canTest = connected && !_testing;
    final visible = _query.isEmpty
        ? options
        : options
              .where((line) => line.name.toLowerCase().contains(_query))
              .toList();
    final current = ref.watch(iosSelectedLineProvider);
    final selected = _draft?.group == lines?.group.name
        ? _draft?.name ?? current
        : current;
    final canApply =
        lines != null &&
        selected != null &&
        selected != current &&
        options.any((line) => line.name == selected);
    final canUse = !_changing && connected && canApply;
    final strings = context.iosMemberStrings;
    return KeyboardInsetHold(
      child: material.Scaffold(
        backgroundColor: SurfaceLevel.page.colorOf(context.colorScheme),
        appBar: material.AppBar(
          foregroundColor: context.colorScheme.onSurface,
          leading: material.IconButton(
            tooltip: material.MaterialLocalizations.of(
              context,
            ).backButtonTooltip,
            icon: const GlyphIcon(AppGlyphs.arrowBack),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          backgroundColor: SurfaceLevel.page.colorOf(context.colorScheme),
          title: Text(strings.managedLines),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: memberPageConstraints,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (options.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: SearchField(
                        fill: SurfaceLevel.card.colorOf(context.colorScheme),
                        hintText: strings.searchLines,
                        onChanged: (value) =>
                            setState(() => _query = value.trim().toLowerCase()),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            options.isEmpty
                                ? connected
                                      ? strings.noSelectableLines
                                      : strings.connectToLoadLines
                                : strings.lineCount(visible.length),
                            style: AppTextStyle.subheadline.of(context),
                          ),
                        ),
                        if (options.isNotEmpty)
                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                key: ValueKey(
                                  canTest,
                                ), // Reset any active press.
                                onPressed: canTest
                                    ? () => _testLines(options)
                                    : null,
                                child: Text(
                                  _testing
                                      ? strings.testingLines
                                      : strings.testLines,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (options.isNotEmpty && visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(strings.noMatchingLines),
                    ),
                  Expanded(
                    child: PrismListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final proxy = visible[index];
                        return ItemPositionProvider(
                          position: ItemPosition.get(index, visible.length),
                          child: _IosLineRow(
                            key: ValueKey(proxy.name),
                            proxy: proxy,
                            selected: selected == proxy.name,
                            onSelect: _changing || !connected
                                ? null
                                : () => setState(() {
                                    _draft = (
                                      group: lines!.group.name,
                                      name: proxy.name,
                                    );
                                  }),
                            onRetest: canTest
                                ? () => _testLines([proxy])
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      !connected
                          ? strings.linesDisconnectedHint
                          : _testing
                          ? strings.linesTestingHint
                          : _tested
                          ? strings.linesTestedHint
                          : strings.lineTestHint,
                      style: AppTextStyle.footnote.of(context),
                    ),
                  ),
                  if (options.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: FilledButton(
                        key: ValueKey(canUse), // Reset any active press.
                        onPressed: canUse
                            ? () => _select(lines, selected)
                            : null,
                        child: Text(strings.useLine),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IosLineRow extends ConsumerWidget {
  const _IosLineRow({
    super.key,
    required this.proxy,
    required this.selected,
    required this.onSelect,
    required this.onRetest,
  });

  final Proxy proxy;
  final bool selected;
  final VoidCallback? onSelect;
  final VoidCallback? onRetest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(
      delayProvider(proxyName: proxy.name, testUrl: iosManagedProbeUrl),
    );
    final phase = ref.watch(
      delayTestPhaseProvider(
        proxyName: proxy.name,
        testUrl: iosManagedProbeUrl,
      ),
    );
    final app = context.appLocalizations;
    final strings = context.iosMemberStrings;
    final canRetest = phase == null && onRetest != null;
    final automatic = proxy.type == 'URLTest' || proxy.type == 'Fallback';
    final flag = automatic ? null : iosLineCountryFlag(proxy.name);
    final label = automatic
        ? strings.autoLineHint
        : phase != null
        ? strings.testingLines
        : delay == null
        ? strings.lineNotTested
        : delay > 0
        ? '$delay ms'
        : delay == delayTimedOutValue
        ? strings.lineTimeout
        : delayFailureText(delay, app);
    return DecorationListItem(
      isSelected: selected,
      leading: flag == null
          ? const GlyphIcon(XBoardGlyphs.router)
          : SizedBox.square(
              dimension: 28,
              child: Center(
                child: EmojiText(flag, style: AppTextStyle.title2.of(context)),
              ),
            ),
      title: Text(proxy.name),
      subtitle: Text(label),
      onPressed: onSelect,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) const SelectionCheck(),
          IconButton(
            key: ValueKey(canRetest),
            tooltip: app.delayTest,
            onPressed: canRetest ? onRetest : null,
            icon: const GlyphIcon(AppGlyphs.refresh),
          ),
        ],
      ),
    );
  }
}
