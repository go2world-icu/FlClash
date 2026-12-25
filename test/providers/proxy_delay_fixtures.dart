part of 'proxies_action_test.dart';

final _delayKey = delayTestKey(_testUrl, 'HK-01');

Future<DelayResult> _delayCall(MockCoreApi api, [String? proxy, String? url]) =>
    api.testDelay(
      proxy ?? any(),
      url: url ?? any(named: 'url'),
      timeout: any(named: 'timeout'),
      abort: any(named: 'abort'),
    );

class _Probe {
  _Probe(this.name, this.url, this.timeout, Future<void>? abort) {
    unawaited(
      abort?.then((_) {
        if (!_answer.isCompleted) {
          aborted = true;
          fail(const CoreMethodException(code: 'cancelled', message: ''));
        }
      }),
    );
  }

  final String name;
  final String url;
  final int? timeout;
  final Completer<DelayResult> _answer = Completer();
  bool aborted = false;

  bool get inFlight => !_answer.isCompleted;

  Future<DelayResult> get future => _answer.future;

  void answer(int value) =>
      _answer.complete(DelayResult(name: name, url: url, value: value));

  void fail(Object error) => _answer.completeError(error);
}

List<_Probe> _stubProbes(
  MockCoreApi api, [
  void Function(_Probe probe)? drive,
]) {
  final probes = <_Probe>[];
  when(() => _delayCall(api)).thenAnswer((invocation) {
    final probe = _Probe(
      invocation.positionalArguments[0] as String,
      invocation.namedArguments[#url] as String,
      invocation.namedArguments[#timeout] as int?,
      invocation.namedArguments[#abort] as Future<void>?,
    );
    probes.add(probe);
    if (drive != null) {
      scheduleMicrotask(() => drive(probe));
    }
    return probe.future;
  });
  return probes;
}

List<Proxy> _nodes(String prefix, int count) =>
    List.generate(count, (index) => Proxy(name: '$prefix-$index', type: 'ss'));
