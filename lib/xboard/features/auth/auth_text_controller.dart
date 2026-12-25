import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

final class AuthTextController extends TextEditingController {
  TextEditingValue? _pending;

  @override
  set value(TextEditingValue next) {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _pending = null;
      super.value = next;
      return;
    }

    // macOS can deliver an edit synchronously during the semantics flush.
    if (next == super.value) return;
    if (_pending == null) binding.addPostFrameCallback(_flush);
    _pending = next;
  }

  void _flush(Duration _) {
    final next = _pending;
    _pending = null;
    if (next != null) super.value = next;
  }

  @override
  void dispose() {
    _pending = null;
    super.dispose();
  }
}
