import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

class DeviceInfoService {
  static Future<Map<String, dynamic>> collectBasicDeviceInfo(
    PackageInfo packageInfo,
  ) async {
    try {
      final deviceInfo = <String, dynamic>{
        'timestamp': DateTime.now().toIso8601String(),
        'platform': Platform.operatingSystem,
        'app_info': {
          'app_name': packageInfo.appName,
          'package_name': packageInfo.packageName,
          'version': packageInfo.version,
          'build_number': packageInfo.buildNumber,
        },
      };

      return {'status': 'success', 'device_info': deviceInfo};
    } catch (e) {
      return {'status': 'error', 'error_message': '收集设备信息时发生错误: $e'};
    }
  }

  static Future<Map<String, dynamic>> collectSystemResources() async {
    try {
      Map<String, dynamic> systemInfo = {
        'timestamp': DateTime.now().toIso8601String(),
        'platform': Platform.operatingSystem,
      };

      // 获取系统资源信息（通用）
      systemInfo['runtime_info'] = {
        'dart_version': Platform.version,
        'environment': Platform.environment.keys.length,
        'executable': Platform.executable,
        'resolved_executable': Platform.resolvedExecutable,
        'script': Platform.script.toString(),
        'number_of_processors': Platform.numberOfProcessors,
        'locale_name': Platform.localeName,
      };

      // Android特有的系统信息
      if (Platform.isAndroid) {
        systemInfo['android_system'] = await _getAndroidSystemInfo();
      }

      return {'status': 'success', 'system_resources': systemInfo};
    } catch (e) {
      return {'status': 'error', 'error_message': '收集系统资源信息时发生错误: $e'};
    }
  }

  static Future<Map<String, dynamic>> _getAndroidSystemInfo() async {
    try {
      // 尝试读取系统文件获取更多信息（这些文件通常可读取，不需要权限）
      Map<String, dynamic> androidSystem = {};

      // CPU信息
      try {
        final cpuInfo = await File('/proc/cpuinfo').readAsString();
        final cpuLines = cpuInfo.split('\n');
        androidSystem['cpu_info'] = {
          'processor_count': cpuLines
              .where((line) => line.startsWith('processor'))
              .length,
          'model_name': cpuLines
              .firstWhere(
                (line) => line.startsWith('model name'),
                orElse: () => '',
              )
              .split(':')
              .last
              .trim(),
          'hardware': cpuLines
              .firstWhere(
                (line) => line.startsWith('Hardware'),
                orElse: () => '',
              )
              .split(':')
              .last
              .trim(),
        };
      } catch (e) {
        androidSystem['cpu_info'] = {'error': 'Unable to read CPU info: $e'};
      }

      // 内存信息
      try {
        final memInfo = await File('/proc/meminfo').readAsString();
        final memLines = memInfo.split('\n');
        Map<String, String> memData = {};
        for (String line in memLines) {
          if (line.contains(':')) {
            final parts = line.split(':');
            if (parts.length >= 2) {
              memData[parts[0].trim()] = parts[1].trim();
            }
          }
        }
        androidSystem['memory_info'] = memData;
      } catch (e) {
        androidSystem['memory_info'] = {
          'error': 'Unable to read memory info: $e',
        };
      }

      // 系统负载
      try {
        final loadAvg = await File('/proc/loadavg').readAsString();
        androidSystem['load_average'] = loadAvg.trim();
      } catch (e) {
        androidSystem['load_average'] = {
          'error': 'Unable to read load average: $e',
        };
      }

      // 系统启动时间
      try {
        final uptime = await File('/proc/uptime').readAsString();
        final uptimeSeconds = double.tryParse(uptime.split(' ')[0]) ?? 0;
        androidSystem['uptime_seconds'] = uptimeSeconds;
        androidSystem['uptime_readable'] =
            '${(uptimeSeconds / 3600).floor()}h ${((uptimeSeconds % 3600) / 60).floor()}m';
      } catch (e) {
        androidSystem['uptime'] = {'error': 'Unable to read uptime: $e'};
      }

      return androidSystem;
    } catch (e) {
      return {'error': 'Failed to get Android system info: $e'};
    }
  }

  static Future<Map<String, dynamic>> collectAppRuntimeInfo() async {
    try {
      Map<String, dynamic> runtimeInfo = {
        'timestamp': DateTime.now().toIso8601String(),
        'platform': Platform.operatingSystem,
        'memory_usage': 'N/A', // Flutter没有直接的内存使用API
        'dart_vm_info': {
          'version': Platform.version,
          'is_debug_mode': true, // 可以通过kDebugMode判断，但这里简化
        },
      };

      return {'status': 'success', 'runtime_info': runtimeInfo};
    } catch (e) {
      return {'status': 'error', 'error_message': '收集应用运行时信息时发生错误: $e'};
    }
  }
}
