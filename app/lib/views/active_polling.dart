import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

/// Polls while `active`; subclasses implement [poll].
mixin ActivePolling<T extends StatefulWidget> on State<T> {
  Timer? _timer;
  bool _busy = false;

  bool get isActive;
  Duration get interval;
  Future<void> poll();

  void syncPolling() {
    if (isActive) {
      _timer ??= Timer.periodic(interval, (_) => _run());
      _run();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _run() async {
    if (_busy || !mounted || !AppStateScope.read(context).isForeground) return;
    _busy = true;
    try {
      await poll();
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
