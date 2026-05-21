import 'dart:async';

import 'package:flutter/material.dart';

class TopStatusController {
  /// Public, derived: `_transient ?? _sticky`. Widgets listen here only.
  final ValueNotifier<String?> message = ValueNotifier(null);

  String? _transient;
  String? _sticky;
  Timer? _clearTimer;

  static const Duration defaultDuration = Duration(seconds: 2);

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
  void setSticky(String? text) {
    _sticky = text;
    _recompute();
  }

  void _recompute() {
    message.value = _transient ?? _sticky;
  }

  void dispose() {
    _clearTimer?.cancel();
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
              : Container(
                  key: ValueKey(msg),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  margin: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(16),
                  ),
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
