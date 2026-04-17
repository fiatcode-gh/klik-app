import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class CameraPreviewWidget extends StatelessWidget {
  final CameraController controller;
  final double borderRadius;
  final bool showFlash;
  final double flashOpacity;

  const CameraPreviewWidget({
    super.key,
    required this.controller,
    this.borderRadius = 16.0,
    this.showFlash = false,
    this.flashOpacity = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    if (!controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    final previewSize = controller.value.previewSize!;
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;

    final aspectRatio = isPortrait
        ? previewSize.height / previewSize.width
        : previewSize.width / previewSize.height;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: aspectRatio,
              child: CameraPreview(controller),
            ),
            // Flash overlay - only visible inside viewfinder
            if (showFlash)
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: flashOpacity,
                  duration: const Duration(milliseconds: 50),
                  child: Container(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
