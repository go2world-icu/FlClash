import 'dart:io';

import 'package:fl_clash/plugins/service.dart';
import 'package:fl_clash/plugins/ios_service.dart';
import 'package:fl_clash/xboard/core/logger/logger.dart';
import 'package:flutter/services.dart';

class IosBoardResolver {
  static const _channel = MethodChannel('com.follow.clash/service');
  static Future<void> _routeQueue = Future.value();

  static Future<List<InternetAddress>> resolve(
    String host, {
    bool requireRoute = true,
  }) async {
    final literal = InternetAddress.tryParse(host);
    final addresses = literal != null
        ? [literal]
        : (await _channel
                      .invokeListMethod<String>('resolveXboardHost', host)
                      .timeout(const Duration(seconds: 4)) ??
                  [])
              .map(InternetAddress.new)
              .toList();
    if (addresses.isEmpty) {
      throw const SocketException('XBoard physical DNS lookup failed');
    }
    final ips = addresses.map((address) => address.address).toList();
    XBoardLogger.info('[PhysicalDNS] $host -> ${ips.join(', ')}');
    final update = _routeQueue.then((_) async {
      if (!await Service()
          .setXboardDirectAddresses(ips)
          .timeout(const Duration(seconds: 3), onTimeout: () => false)) {
        XBoardLogger.warning(
          '[PhysicalRoute] $host unavailable (${ips.length} addresses)',
        );
        if (requireRoute) {
          throw const SocketException('XBoard physical route unavailable');
        }
      }
    });
    _routeQueue = update.catchError((Object _) {});
    await update;
    return addresses;
  }
}
