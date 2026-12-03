import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:rust_api/rust_api.dart' show NetworkState;

Stream<NetworkState> iosNetworkChanges() =>
    Connectivity().onConnectivityChanged.map(
      (results) => NetworkState(
        wifi: results.contains(ConnectivityResult.wifi),
        vpn: results.contains(ConnectivityResult.vpn),
      ),
    );
