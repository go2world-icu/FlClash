import 'dart:async';
import 'dart:convert';

import 'package:fl_clash/core/api/frame_channel.dart';
import 'package:flutter/services.dart';

final class IosFrameChannel implements SessionFrameChannel {
  static const _pollWaitMs = 10000;

  IosFrameChannel({MethodChannel? channel, void Function(int)? onSession})
    : _channel = channel ?? const MethodChannel('com.follow.clash/core');

  final MethodChannel _channel;
  final _frames = StreamController<Uint8List>.broadcast();
  final _events = StreamController<ChannelEvent>.broadcast();
  int _generation = 0;
  bool _connected = false;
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
    unawaited(_pollLoop(_generation));
  }

  @override
  void disconnect([Object? error]) {
    if (!_connected) return;
    _connected = false;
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

  Future<void> _pollLoop(int generation) async {
    while (_connected && generation == _generation) {
      final started = Stopwatch()..start();
      try {
        final response = await _channel.invokeMethod<Uint8List>(
          'invokeMethod',
          jsonEncode({
            'method': 'getEvents',
            'stream': _stream,
            'data': _sequence,
            'waitMs': _pollWaitMs,
          }),
        );
        if (!_connected || generation != _generation) return;
        if (response == null) {
          await _retryDelay();
          continue;
        }
        final decoded = jsonDecode(utf8.decode(response));
        if (decoded is! Map<String, dynamic> || decoded['error'] != null) {
          await _retryDelay();
          continue;
        }
        final stream = decoded['stream'] as String?;
        if (_stream != stream) _sequence = 0;
        _stream = stream;
        final events = decoded['events'] as List? ?? const [];
        for (final event in events) {
          if (event is String) {
            _frames.add(Uint8List.fromList(utf8.encode(event)));
          }
        }
        _sequence = decoded['seq'] as int? ?? _sequence;
        if (events.isEmpty && started.elapsedMilliseconds < 100) {
          await _retryDelay();
        }
      } catch (_) {
        if (!_connected || generation != _generation) return;
        await _retryDelay();
      }
    }
  }

  Future<void> _retryDelay() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Future<void> close() async {
    disconnect();
    await _frames.close();
    await _events.close();
  }
}
