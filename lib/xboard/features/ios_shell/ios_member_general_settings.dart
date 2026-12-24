import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/config/general.dart'
    show
        AuthenticationAccountItem,
        AuthenticationItem,
        AuthenticationPasswordItem,
        DelayTestTimeoutItem,
        ExternalControllerSecretItem,
        FindProcessItem,
        HostsItem,
        PortItem,
        UaItem;
import 'package:fl_clash/views/config/on_demand.dart';
import 'package:fl_clash/views/config/override.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ios_member_setting_controls.dart';
import 'member_connection.dart';

extension on GeneralOverrideKey {
  String label(AppLocalizations l) => switch (this) {
    GeneralOverrideKey.testUrl => l.testUrl,
    GeneralOverrideKey.unifiedDelay => l.unifiedDelay,
    GeneralOverrideKey.tcpConcurrent => l.tcpConcurrent,
    GeneralOverrideKey.ipv6 => 'IPv6',
  };
}

typedef _GeneralState = OverrideState<GeneralOverrideKey, PatchClashConfig>;

_GeneralState _generalOverrides(PatchClashConfig config) =>
    (model: config, keys: config.generalOverrideKeys);

PatchClashConfig _setGeneralOverrides(
  PatchClashConfig config,
  _GeneralState state,
) => state.model.copyWith(generalOverrideKeys: state.keys);

String _generalOverrideDescription(AppLocalizations l) => l.generalOverrideDesc;

String? _validateTestUrl(String? value, AppLocalizations l) =>
    value?.isUrl == true ? null : l.urlTip(l.testUrl);

const _generalOverrideSpec = _GeneralOverrideSpec();

class _GeneralOverrideSpec
    extends OverrideSpec<GeneralOverrideKey, PatchClashConfig> {
  const _GeneralOverrideSpec();

  @override
  OverrideTarget<GeneralOverrideKey, PatchClashConfig> get target =>
      const PatchOverrideTarget(
        get: _generalOverrides,
        set: _setGeneralOverrides,
        description: _generalOverrideDescription,
      );

  @override
  String title(AppLocalizations l) => l.core;

  @override
  List<GeneralOverrideKey> get values => GeneralOverrideKey.values;

  @override
  NullStatusIllustration get illustration => NullStatusIllustration.data;

  @override
  PatchClashConfig get defaults => defaultClashConfig;

  @override
  String label(GeneralOverrideKey key, AppLocalizations l) => key.label(l);

  @override
  ConfigLabel? description(GeneralOverrideKey key) => switch (key) {
    GeneralOverrideKey.ipv6 => (l) => l.ipv6Desc,
    _ => null,
  };

  @override
  OverrideField<PatchClashConfig> fieldOf(GeneralOverrideKey key) =>
      switch (key) {
        GeneralOverrideKey.testUrl => TextOverrideField(
          (config) => config.testUrl,
          (config, value) => config.copyWith(testUrl: value),
          maxLength: TextInputLimits.url,
          validator: _validateTestUrl,
          allowEmpty: false,
        ),
        GeneralOverrideKey.unifiedDelay => ToggleOverrideField(
          (config) => config.unifiedDelay,
          (config, value) => config.copyWith(unifiedDelay: value),
        ),
        GeneralOverrideKey.tcpConcurrent => ToggleOverrideField(
          (config) => config.tcpConcurrent,
          (config, value) => config.copyWith(tcpConcurrent: value),
        ),
        GeneralOverrideKey.ipv6 => ToggleOverrideField(
          (config) => config.ipv6,
          (config, value) => config.copyWith(ipv6: value),
        ),
      };
}

ConfigToggleItem _clashToggle({
  required ConfigLabel title,
  required bool Function(PatchClashConfig state) select,
  required PatchClashConfig Function(PatchClashConfig state, bool value) update,
}) {
  return ConfigToggleItem(
    title: title,
    selector: patchClashConfigProvider.select(select),
    onChanged: (ref, value) => ref
        .read(patchClashConfigProvider.notifier)
        .update((state) => update(state, value)),
  );
}

ConfigToggleItem _appSettingToggle({
  required ConfigLabel title,
  required bool Function(AppSettingProps state) select,
  required AppSettingProps Function(AppSettingProps state, bool value) update,
}) {
  return ConfigToggleItem(
    title: title,
    selector: appSettingProvider.select(select),
    onChanged: (ref, value) => ref
        .read(appSettingProvider.notifier)
        .update((state) => update(state, value)),
  );
}

List<Widget> _startupItems(AppLocalizations l) {
  return [
    if (system.isDesktop || system.isAndroid)
      _appSettingToggle(
        title: (l) => l.autoLaunch,
        select: (state) => state.autoLaunch,
        update: (state, value) => state.copyWith(autoLaunch: value),
      ),
    if (system.isDesktop)
      _appSettingToggle(
        title: (l) => l.silentLaunch,
        select: (state) => state.silentLaunch,
        update: (state, value) => state.copyWith(silentLaunch: value),
      ),
    _appSettingToggle(
      title: (l) => l.autoRun,
      select: (state) => state.autoRun,
      update: (state, value) => state.copyWith(autoRun: value),
    ),
    ListItem.open(title: Text(l.onDemand), widget: const OnDemandView()),
    _appSettingToggle(
      title: (l) => l.minimizeOnExit,
      select: (state) => state.minimizeOnExit,
      update: (state, value) => state.copyWith(minimizeOnExit: value),
    ),
    if (system.isAndroid) ...[
      _appSettingToggle(
        title: (l) => l.exclude,
        select: (state) => state.hidden,
        update: (state, value) => state.copyWith(hidden: value),
      ),
      _appSettingToggle(
        title: (l) => l.showNotificationStopAction,
        select: (state) => state.showNotificationStopAction,
        update: (state, value) =>
            state.copyWith(showNotificationStopAction: value),
      ),
    ],
  ];
}

List<Widget> _requestItems() {
  return [
    const UaItem(),
    _appSettingToggle(
      title: (l) => l.checkCertificate,
      select: (state) => state.checkCertificate,
      update: (state, value) => state.copyWith(checkCertificate: value),
    ),
  ];
}

List<Widget> _inboundItems({
  required bool authentication,
  required bool externalController,
}) {
  return [
    const PortItem(),
    _clashToggle(
      title: (l) => l.allowLan,
      select: (state) => state.allowLan,
      update: (state, value) => state.copyWith(allowLan: value),
    ),
    _clashToggle(
      title: (l) => l.externalController,
      select: (state) =>
          state.externalController == ExternalControllerStatus.open,
      update: (state, value) => state
          .copyWith(
            externalController: value
                ? ExternalControllerStatus.open
                : ExternalControllerStatus.close,
          )
          .ensureControllerSecret(),
    ),
    if (externalController) ...[
      const ExternalControllerSecretItem(),
      _clashToggle(
        title: (l) => l.externalControllerCors,
        select: (state) => state.externalControllerCors,
        update: (state, value) => state.copyWith(externalControllerCors: value),
      ),
    ],
    const AuthenticationItem(),
    if (authentication) ...const [
      AuthenticationAccountItem(),
      AuthenticationPasswordItem(),
    ],
  ];
}

List<Widget> _connectionItems({required bool ios}) {
  return [
    const DelayTestTimeoutItem(),
    _appSettingToggle(
      title: (l) => l.trafficUsage,
      select: (state) => state.trafficStatistics,
      update: (state, value) => state.copyWith(trafficStatistics: value),
    ),
    if (!ios) const FindProcessItem(),
    _appSettingToggle(
      title: (l) => l.autoCloseConnections,
      select: (state) => state.closeConnections,
      update: (state, value) => state.copyWith(closeConnections: value),
    ),
    _appSettingToggle(
      title: (l) => l.onlyStatisticsProxy,
      select: (state) => state.onlyStatisticsProxy,
      update: (state, value) => state.copyWith(onlyStatisticsProxy: value),
    ),
  ];
}

List<Widget> _logItems() {
  return [
    _appSettingToggle(
      title: (l) => l.logcat,
      select: (state) => state.openLogs,
      update: (state, value) => state.copyWith(openLogs: value),
    ),
  ];
}

class IosMemberCoreSettings extends StatelessWidget {
  const IosMemberCoreSettings({super.key});

  @override
  Widget build(BuildContext context) {
    return OverrideSection(
      title: context.appLocalizations.core,
      spec: _generalOverrideSpec,
      items: [
        const HostsItem(key: ValueKey(#hosts)),
        ConfigToggleItem(
          key: const ValueKey(#appendSystemDns),
          title: _appendSystemDns,
          selector: networkSettingProvider.select(_appendSystemDnsSelector),
          onChanged: _updateAppendSystemDns,
        ),
      ],
    );
  }
}

String _appendSystemDns(AppLocalizations l) => l.appendSystemDns;

bool _appendSystemDnsSelector(NetworkProps state) => state.appendSystemDns;

void _updateAppendSystemDns(WidgetRef ref, bool value) => ref
    .read(networkSettingProvider.notifier)
    .update((state) => state.copyWith(appendSystemDns: value));

class IosMemberGeneralSettings extends ConsumerWidget {
  const IosMemberGeneralSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final ios = ref.watch(memberUsesIosTunnelProvider);
    final authentication = ref.watch(
      networkSettingProvider.select((state) => state.authentication.enable),
    );
    final externalController = ref.watch(
      patchClashConfigProvider.select(
        (state) => state.externalController == ExternalControllerStatus.open,
      ),
    );
    return IosMemberSettingsPage(
      title: l.general,
      sections: [
        if (!ios)
          generateSection(
            title: l.startupAndBackground,
            items: _startupItems(l),
            footer: l.autoRunDesc,
          ),
        generateSection(
          title: l.requests,
          items: _requestItems(),
          footer: l.checkCertificateDesc,
        ),
        generateSection(
          title: l.inbound,
          items: _inboundItems(
            authentication: authentication,
            externalController: externalController,
          ),
          footer: [
            l.externalControllerDesc,
            if (externalController) l.externalControllerCorsDesc,
          ].join('\n'),
        ),
        generateSection(
          title: l.connection,
          items: _connectionItems(ios: ios),
        ),
        const IosMemberCoreSettings(),
        generateSection(
          title: l.logsAndDiagnostics,
          items: _logItems(),
          footer: l.logcatDesc,
          last: true,
        ),
      ],
    );
  }
}
