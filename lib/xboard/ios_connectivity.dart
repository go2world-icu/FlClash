import 'dart:async';

import 'package:fl_clash/plugins/app.dart';
import 'package:rust_api/rust_api.dart' show NetworkState;

Stream<NetworkState> iosNetworkChanges() => app!.networkChanges;
