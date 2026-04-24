import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class GalleryThumbnailButton extends StatelessWidget {
  final String? lastPhotoPath;

  const GalleryThumbnailButton({
    super.key,
    required this.lastPhotoPath,
  });

  bool get _hasPhoto => lastPhotoPath != null && lastPhotoPath!.isNotEmpty;

  void _showLastPhotoBottomSheet(BuildContext context) {
    if (!_hasPhoto) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _LastPhotoBottomSheet(lastPhotoPath: lastPhotoPath!),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Always reserve space to prevent layout shift when photo appears
    return Container(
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
          ? GestureDetector(
              onTap: () => _showLastPhotoBottomSheet(context),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.file(
                  File(lastPhotoPath!),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.grey[900],
                    child: const Icon(Icons.broken_image, color: Colors.white54),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _LastPhotoBottomSheet extends StatelessWidget {
  final String lastPhotoPath;

  const _LastPhotoBottomSheet({required this.lastPhotoPath});

  Future<void> _sharePhoto(BuildContext context) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(lastPhotoPath)]));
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
            constraints: const BoxConstraints(
              maxHeight: 300,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(lastPhotoPath),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  color: Colors.grey[900],
                  child: const Center(
                    child: Icon(Icons.broken_image, color: Colors.white54, size: 48),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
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
        ],
      ),
    );
  }
}