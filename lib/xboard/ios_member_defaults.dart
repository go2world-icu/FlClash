import 'package:fl_clash/common/preferences.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/config_check.dart';
import 'package:fl_clash/xboard/ios_member_direct_dns.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _directDnsInitialized = 'iosMemberDirectDnsInitialized';

bool _initializeColorTray = false;

Future<void> captureXBoardStartupDefaults() async {
  final savedAppSettings = (await preferences
      .getConfigMap())?['appSettingProps'];
  _initializeColorTray =
      savedAppSettings is! Map ||
      !savedAppSettings.containsKey('monochromeTrayIcon');
}

Future<Config> prepareXBoardStartupConfig(Config config) async {
  if (_initializeColorTray && config.appSettingProps.monochromeTrayIcon) {
    final updated = config.copyWith(
      appSettingProps: config.appSettingProps.copyWith(
        monochromeTrayIcon: false,
      ),
    );
    if (await preferences.saveConfig(updated)) config = updated;
  }
  return prepareIosMemberStartupConfig(config);
}

Future<Config> prepareIosMemberStartupConfig(Config config) async {
  if (!usesIosMemberPanel) return config;
  final initialized = await initializeIosMemberDirectDns(config);
  return initialized.copyWith(
    appSettingProps: initialized.appSettingProps.copyWith(autoRun: false),
  );
}

Future<Config> initializeIosMemberDirectDns(Config config) async {
  if (!await preferences.isInit) return config;
  final store = await SharedPreferences.getInstance();
  if (store.getBool(_directDnsInitialized) ?? false) return config;

  final patch = config.patchClashConfig;
  const key = DnsOverrideKey.directNameserver;
  if (!patch.dnsOverrideKeys.contains(key)) {
    config = config.copyWith(patchClashConfig: setSystemDirectDns(patch, true));
    if (!await preferences.saveConfig(config)) return config;
  }
  await store.setBool(_directDnsInitialized, true);
  return config;
}
