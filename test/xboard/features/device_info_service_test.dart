import 'dart:io';

import 'package:fl_clash/xboard/features/remote_task/services/device_info_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  group('DeviceInfoService.collectSystemResources', () {
    test('reports dart runtime platform facts', () async {
      final result = await DeviceInfoService.collectSystemResources();
      expect(result['status'], 'success');
      final system = result['system_resources'] as Map<String, dynamic>;
      expect(system['platform'], Platform.operatingSystem);
      final runtime = system['runtime_info'] as Map<String, dynamic>;
      expect(runtime['number_of_processors'], Platform.numberOfProcessors);
      expect(runtime['dart_version'], Platform.version);
      expect(runtime['locale_name'], Platform.localeName);
    });
  });

  group('DeviceInfoService.collectAppRuntimeInfo', () {
    test('reports the dart vm version', () async {
      final result = await DeviceInfoService.collectAppRuntimeInfo();
      expect(result['status'], 'success');
      final runtime = result['runtime_info'] as Map<String, dynamic>;
      expect(runtime['platform'], Platform.operatingSystem);
      expect((runtime['dart_vm_info'] as Map)['version'], Platform.version);
    });
  });

  group('DeviceInfoService.collectBasicDeviceInfo', () {
    test('uses the app version supplied by bootstrap', () async {
      final packageInfo = PackageInfo(
        appName: 'ToWorld',
        packageName: 'uk.toworld.clash',
        version: '0.9.6',
        buildNumber: '2026120302',
      );
      final result = await DeviceInfoService.collectBasicDeviceInfo(
        packageInfo,
      );
      expect(result['status'], 'success');
      final info = result['device_info'] as Map<String, dynamic>;
      expect(info['platform'], Platform.operatingSystem);
      expect(info['app_info'], {
        'app_name': 'ToWorld',
        'package_name': 'uk.toworld.clash',
        'version': '0.9.6',
        'build_number': '2026120302',
      });
      expect(info, isNot(contains('device_info')));
    });
  });
}
