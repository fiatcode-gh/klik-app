import 'package:flutter/material.dart';
import 'package:klik/core/theme/cinematic_decorations.dart';
import 'package:vibration/vibration.dart';

class CaptureButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool isCapturing;

  const CaptureButton({
    super.key,
    required this.onTap,
    this.isCapturing = false,
  });

  @override
  State<CaptureButton> createState() => _CaptureButtonState();
}

class _CaptureButtonState extends State<CaptureButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.isCapturing) return;
    debugPrint('[Vibration] CaptureButton tapped!');
    final hasVibrator = await Vibration.hasVibrator();
    debugPrint('[Vibration] hasVibrator: $hasVibrator');
    if (hasVibrator == true) {
      debugPrint('[Vibration] Vibrating with duration=100, amplitude=255!');
      Vibration.vibrate(duration: 100, amplitude: 255);
    } else {
      debugPrint('[Vibration] No vibrator available');
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.isCapturing ? null : _handleTap,
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: widget.isCapturing ? 0.85 : _pulseAnimation.value,
            child: child,
          );
        },
        child: Container(
          width: 80,
          height: 80,
          decoration: CinematicDecorations.captureButtonGradient(),
        ),
      ),
    );
  }
}
