import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/core/spill.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';

import 'service.dart';

const _coreChannel = MethodChannel('$packageName/core');
const _isolateDecodeBytes = 50 * 1024;
final _utf8JsonDecoder = utf8.decoder.fuse(json.decoder);

Map<String, Object?> _decodeIosCoreResponse(
  (Uint8List, CoreResultModel?) request,
) {
  final (data, model) = request;
  final decoded = _utf8JsonDecoder.convert(data);
  if (decoded is! Map) {
    throw const FormatException('Invalid iOS Core response envelope');
  }
  final envelope = Map<String, Object?>.from(decoded);
  if (!envelope.containsKey('result') ||
      envelope['error'] != null && envelope['error'] is! Map) {
    throw const FormatException('Invalid iOS Core response envelope');
  }
  return withResultModel(model, envelope);
}

Future<CoreMethodResponse> invokeIosCoreMethod(
  CoreMethodCall call, {
  CoreResultModel? model,
}) async {
  try {
    final data = await _coreChannel.invokeMethod<Uint8List>(
      'invokeMethod',
      json.encode(call),
    );
    if (data == null || data.isEmpty) {
      throw CoreMethodException(
        code: 'ipc_empty_reply',
        message: 'Core did not answer ${call.method.wireName}',
      );
    }
    final effectiveModel = model ?? coreResultModelOf(call.method);
    final request = (data, effectiveModel);
    final envelope = data.length < _isolateDecodeBytes
        ? _decodeIosCoreResponse(request)
        : await compute(_decodeIosCoreResponse, request);
    final reply = CoreMethodResponse.fromJson(envelope);
    await _checkIosReplyId(call, reply);
    final resolved = await resolveSpilledResponse(reply, model: effectiveModel);
    await _checkIosReplyId(call, resolved);
    return resolved;
  } on FormatException {
    throw _invalidIosReply(call);
  } on TypeError {
    throw _invalidIosReply(call);
  }
}

Future<void> _checkIosReplyId(
  CoreMethodCall call,
  CoreMethodResponse reply,
) async {
  if (call.id != null && reply.id != call.id) {
    await discardSpilledResponse(reply);
    throw _invalidIosReply(call);
  }
}

CoreMethodException _invalidIosReply(CoreMethodCall call) =>
    CoreMethodException(
      code: 'ipc_invalid_reply',
      message: 'Invalid reply for ${call.method.wireName} (${call.id})',
    );

abstract mixin class IosServiceListener {
  void onServiceCrash(String message) {}

  void onServiceStatus(String status, int runTime) {}
}

bool dispatchIosServiceCall(MethodCall call, List<ServiceListener> listeners) {
  final void Function(IosServiceListener) deliver;
  switch (call.method) {
    case 'status':
      try {
        final data = jsonDecode(call.arguments as String? ?? '{}') as Map;
        final status = data['status'] as String? ?? '';
        final runTime = data['runTime'] as int? ?? 0;
        deliver = (listener) => listener.onServiceStatus(status, runTime);
      } catch (error) {
        commonPrint.log(
          'Unable to decode iOS service status: $error',
          logLevel: LogLevel.error,
        );
        return true;
      }
    case 'crash':
      final message = call.arguments as String? ?? '';
      deliver = (listener) => listener.onServiceCrash(message);
    default:
      return false;
  }
  for (final listener in listeners.whereType<IosServiceListener>()) {
    try {
      deliver(listener);
    } catch (error) {
      commonPrint.log(
        'Unable to dispatch iOS service ${call.method}: $error',
        logLevel: LogLevel.error,
      );
    }
  }
  return true;
}

extension IosServiceMethods on Service {
  Future<bool> ping() async {
    try {
      final response = await methodChannel.invokeMethod<Object?>(
        'invokeMethod',
        json.encode({'method': 'ping'}),
      );
      return response != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setXboardDirectAddresses(List<String> addresses) async {
    try {
      return await methodChannel.invokeMethod<bool>(
            'setXboardDirectAddresses',
            addresses,
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<IosCoreState?> coreState() async {
    try {
      final response = await methodChannel.invokeMethod<Object?>(
        'invokeMethod',
        json.encode({'method': 'getCoreState'}),
      );
      final String? text;
      if (response is String) {
        text = response;
      } else if (response is Uint8List) {
        text = utf8.decode(response);
      } else {
        text = null;
      }
      if (text == null) return null;
      final data = json.decode(text);
      if (data is! Map || !data.containsKey('coreBooted')) return null;
      return IosCoreState(
        booted: data['coreBooted'] == true,
        tunStarted: data['tunStarted'] == true,
        error: (data['error'] as String?) ?? '',
        tunStack: data['tunStack'] as String?,
        startupConfigDigest: data['startupConfigDigest'] as String?,
        startupSetupParams: switch (data['startupSetupParams']) {
          final Map<String, dynamic> params => SetupParams.fromJson(params),
          _ => null,
        },
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> saveState(SharedState state) async {
    return await methodChannel.invokeMethod<String>(
          'saveState',
          json.encode(state),
        ) ??
        '';
  }
}

class IosCoreState {
  const IosCoreState({
    required this.booted,
    required this.tunStarted,
    required this.error,
    this.tunStack,
    this.startupConfigDigest,
    this.startupSetupParams,
  });

  final bool booted;
  final bool tunStarted;
  final String error;
  final String? tunStack;
  final String? startupConfigDigest;
  final SetupParams? startupSetupParams;
}
