import 'dart:async';

import 'package:flutter/material.dart';

class TopStatusController {
  /// Public, derived: `_transient ?? _sticky`. Widgets listen here only.
  final ValueNotifier<String?> message = ValueNotifier(null);

  String? _transient;
  String? _sticky;
  Timer? _clearTimer;

  static const Duration defaultDuration = Duration(seconds: 2);
  static const Duration _minStickyDuration = Duration(seconds: 1);

  DateTime? _stickyShownAt;
  Timer? _pendingStickyClearTimer;

  void show(String text, {Duration duration = defaultDuration}) {
    _clearTimer?.cancel();
    _transient = text;
    _recompute();
    _clearTimer = Timer(duration, () {
      _transient = null;
      _recompute();
    });
  }

  /// Sustained background status — no auto-clear. Pass `null` to clear it.
  /// Transient messages from [show] still take precedence while they're active.
  /// Once a sticky message becomes visible it stays for at least
  /// [_minStickyDuration] even if [setSticky(null)] is called sooner.
  void setSticky(String? text) {
    if (text != null) {
      _pendingStickyClearTimer?.cancel();
      _pendingStickyClearTimer = null;
      // Only record the start time when transitioning from null → visible.
      if (_sticky == null) {
        _stickyShownAt = DateTime.now();
      }
      _sticky = text;
      _recompute();
    } else {
      // null branch — request to clear.
      if (_sticky == null) return; // already clear, no-op

      final elapsed = DateTime.now().difference(_stickyShownAt!);
      if (elapsed >= _minStickyDuration) {
        // Floor already met — clear immediately.
        _sticky = null;
        _stickyShownAt = null;
        _pendingStickyClearTimer?.cancel();
        _pendingStickyClearTimer = null;
        _recompute();
      } else {
        // Defer until the floor is reached.
        _pendingStickyClearTimer?.cancel();
        _pendingStickyClearTimer = Timer(_minStickyDuration - elapsed, () {
          _sticky = null;
          _stickyShownAt = null;
          _pendingStickyClearTimer = null;
          _recompute();
        });
      }
    }
  }

  void _recompute() {
    message.value = _transient ?? _sticky;
  }

  void dispose() {
    _clearTimer?.cancel();
    _pendingStickyClearTimer?.cancel();
    message.dispose();
  }
}

class TopStatusText extends StatelessWidget {
  final TopStatusController controller;

  const TopStatusText({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: controller.message,
      builder: (context, msg, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: msg == null
              ? const SizedBox.shrink(key: ValueKey('empty'))
              : KeyedSubtree(
                  key: ValueKey(msg),
                  child: Text(
                    msg,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ),
        );
      },
    );
  }
}
