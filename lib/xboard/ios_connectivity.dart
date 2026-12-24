import 'dart:async';

import 'package:fl_clash/plugins/app.dart';
import 'package:native/native.dart' show NetworkState;

Stream<NetworkState> iosNetworkChanges() => app!.networkChanges;
