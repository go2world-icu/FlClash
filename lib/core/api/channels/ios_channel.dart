import 'dart:async';
import 'dart:convert';

import 'package:fl_clash/core/api/frame_channel.dart';
import 'package:flutter/services.dart';

final class IosFrameChannel implements SessionFrameChannel {
  IosFrameChannel({MethodChannel? channel, void Function(int)? onSession})
    : _channel = channel ?? const MethodChannel('com.follow.clash/core');

  final MethodChannel _channel;
  final _frames = StreamController<Uint8List>.broadcast();
  final _events = StreamController<ChannelEvent>.broadcast();
  int _generation = 0;
  bool _connected = false;
  Timer? _poller;
  bool _polling = false;
  String? _stream;
  int _sequence = 0;

  @override
  Stream<Uint8List> get frames => _frames.stream;

  @override
  Stream<ChannelEvent> get events => _events.stream;

  @override
  int? get generation => _connected ? _generation : null;

  @override
  void connect() {
    if (_connected) return;
    _connected = true;
    _events.add(ChannelConnected(++_generation));
    _poller = Timer.periodic(const Duration(milliseconds: 150), (_) {
      unawaited(_pollEvents(_generation));
    });
  }

  @override
  void disconnect([Object? error]) {
    if (!_connected) return;
    _connected = false;
    _poller?.cancel();
    _poller = null;
    _stream = null;
    _sequence = 0;
    _events.add(ChannelDisconnected(_generation, error: error));
  }

  @override
  Future<int> waitUntilConnected(Duration timeout) {
    final current = generation;
    if (current != null) return Future.value(current);
    return events
        .firstWhere((event) => event is ChannelConnected)
        .then((event) => (event as ChannelConnected).generation)
        .timeout(timeout);
  }

  @override
  void send(List<int> frame) {
    if (!_connected) throw StateError('The iOS Core session is closed');
    final generation = _generation;
    unawaited(_send(frame, generation));
  }

  Future<void> _send(List<int> frame, int generation) async {
    try {
      final response = await _channel.invokeMethod<Object?>(
        'invokeMethod',
        utf8.decode(frame),
      );
      if (!_connected || generation != _generation) return;
      switch (response) {
        case Uint8List():
          _frames.add(response);
        case String():
          _frames.add(Uint8List.fromList(utf8.encode(response)));
        default:
          disconnect(StateError('Empty iOS Core response'));
      }
    } catch (error) {
      if (_connected && generation == _generation) disconnect(error);
    }
  }

  Future<void> _pollEvents(int generation) async {
    if (_polling || !_connected) return;
    _polling = true;
    try {
      final response = await _channel.invokeMethod<Uint8List>(
        'invokeMethod',
        jsonEncode({
          'method': 'getEvents',
          'stream': _stream,
          'data': _sequence,
        }),
      );
      if (!_connected || generation != _generation || response == null) return;
      final batch = jsonDecode(utf8.decode(response)) as Map<String, dynamic>;
      final stream = batch['stream'] as String?;
      if (_stream != stream) _sequence = 0;
      _stream = stream;
      for (final event in batch['events'] as List? ?? const []) {
        if (event is String) {
          _frames.add(Uint8List.fromList(utf8.encode(event)));
        }
      }
      _sequence = batch['seq'] as int? ?? _sequence;
    } catch (_) {
      // The next poll retries while the tunnel remains connected.
    } finally {
      _polling = false;
    }
  }

  @override
  Future<void> close() async {
    disconnect();
    await _frames.close();
    await _events.close();
  }
}
