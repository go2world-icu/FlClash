part of 'resources_view_test.dart';

class _UpdatingModule extends MitmModulesAction {
  _UpdatingModule({this.gate});

  final Completer<void>? gate;
  final updated = <int>[];

  @override
  Future<MitmModule> updateModule(MitmModule module) async {
    if (gate != null) {
      await gate!.future;
    }
    updated.add(module.id);
    return module.copyWith(enabled: false, accepted: null, scripts: 1);
  }
}
