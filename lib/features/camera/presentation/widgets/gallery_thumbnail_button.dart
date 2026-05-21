import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:klik/features/capture_queue/domain/entities/capture_queue_state.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';

class GalleryThumbnailButton extends StatelessWidget {
  final CaptureQueue captureQueue;

  const GalleryThumbnailButton({super.key, required this.captureQueue});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CaptureQueueState>(
      valueListenable: captureQueue.listenable,
      builder: (context, queueState, _) {
        final latest = queueState.latest;
        return _ThumbnailButton(
          capture: latest,
          onTap: () => _onTap(context, latest),
        );
      },
    );
  }

  void _onTap(BuildContext context, QueuedCapture? capture) {
    if (capture == null) return;
    if (capture.state == QueuedCaptureState.pending ||
        capture.state == QueuedCaptureState.styling) {
      // Block tap while developing.
      return;
    }
    if (capture.state == QueuedCaptureState.failed) return;

    final displayPath = capture.styledJpegPath ?? capture.rawJpegPath;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _LastPhotoBottomSheet(
        photoPath: displayPath,
        savedFilePath: capture.savedFilePath,
      ),
    );
  }
}

class _ThumbnailButton extends StatelessWidget {
  final QueuedCapture? capture;
  final VoidCallback onTap;

  const _ThumbnailButton({required this.capture, required this.onTap});

  bool get _hasPhoto => capture != null;
  bool get _isDeveloping =>
      capture != null &&
      (capture!.state == QueuedCaptureState.pending ||
          capture!.state == QueuedCaptureState.styling);
  bool get _isFailed =>
      capture != null && capture!.state == QueuedCaptureState.failed;

  String? get _imagePath {
    if (capture == null) return null;
    return capture!.styledJpegPath ?? capture!.rawJpegPath;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _hasPhoto && !_isDeveloping && !_isFailed ? onTap : null,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _hasPhoto ? Colors.white24 : Colors.transparent,
            width: 1,
          ),
        ),
        child: _hasPhoto
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.file(
                      File(_imagePath!),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[900],
                        child: const Icon(
                          Icons.broken_image,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ),
                  if (_isDeveloping)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.55),
                        child: const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_isFailed)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.55),
                        child: const Center(
                          child: Icon(
                            Icons.error_outline,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                ],
              )
            : null,
      ),
    );
  }
}

class _LastPhotoBottomSheet extends StatelessWidget {
  final String photoPath;
  final String? savedFilePath;

  const _LastPhotoBottomSheet({
    required this.photoPath,
    required this.savedFilePath,
  });

  Future<void> _sharePhoto(BuildContext context) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(photoPath)]));
  }

  Future<void> _openGallery(BuildContext context) async {
    // Launch the user's default gallery app in normal browse mode — same as
    // tapping its launcher icon. ACTION_VIEW with a directory MIME goes into
    // picker mode on many devices (broken navigation, waiting for an image
    // selection to return). ACTION_MAIN + CATEGORY_APP_GALLERY is the
    // documented browse-mode entry point. Klik appears in the album list.
    const intent = AndroidIntent(
      action: 'android.intent.action.MAIN',
      category: 'android.intent.category.APP_GALLERY',
      flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
    );
    try {
      await intent.launch();
      return;
    } catch (_) {
      // Fall through to single-file fallback.
    }
    // Fallback: if no gallery app handled the launch intent, open the most
    // recently saved photo in the file viewer.
    final path = savedFilePath;
    if (path == null || path.isEmpty) return;
    await OpenFilex.open(path);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141414),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Container(
            margin: const EdgeInsets.all(16),
            constraints: const BoxConstraints(maxHeight: 300),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(photoPath),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  color: Colors.grey[900],
                  child: const Center(
                    child: Icon(
                      Icons.broken_image,
                      color: Colors.white54,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _sharePhoto(context),
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFB300),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: (savedFilePath == null || savedFilePath!.isEmpty)
                    ? null
                    : () => _openGallery(context),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Open Gallery'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
