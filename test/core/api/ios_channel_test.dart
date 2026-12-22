import 'dart:convert';

import 'package:fl_clash/core/api/channels/ios_channel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('iOS channel forwards RPC results and Concord notifications', () async {
    const method = MethodChannel('test/ios/core');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var polls = 0;
    messenger.setMockMethodCallHandler(method, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      if (request['method'] == 'getEvents') {
        polls++;
        expect(request['waitMs'], 10000);
        return Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'stream': 'session',
              'seq': 1,
              'events': polls == 1
                  ? ['{"jsonrpc":"2.0","method":"state.changed","params":{}}']
                  : <String>[],
            }),
          ),
        );
      }
      return Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': request['id'],
            'result': [1, 2],
          }),
        ),
      );
    });
    addTearDown(() => messenger.setMockMethodCallHandler(method, null));

    final channel = IosFrameChannel(channel: method)..connect();
    addTearDown(channel.close);
    final responses = channel.frames
        .take(2)
        .map((frame) => jsonDecode(utf8.decode(frame)) as Map)
        .toList();
    channel.send(utf8.encode('{"jsonrpc":"2.0","id":7,"method":"sample"}'));
    final frames = await responses.timeout(const Duration(seconds: 2));
    final rpc = frames.firstWhere((frame) => frame['id'] == 7);
    expect(rpc['result'], [1, 2]);
    final notification = frames.firstWhere(
      (frame) => frame['method'] == 'state.changed',
    );
    expect(notification['params'], isEmpty);
  });
}
