import 'dart:io';
import 'package:fpdart/fpdart.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:klik/core/constants/app_constants.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';

class PhotoRepositoryImpl implements PhotoRepository {
  final GalleryLocalDataSource localDataSource;

  PhotoRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, PhotoMetadata>> getMetadata(String photoPath) async {
    return localDataSource.getMetadata(photoPath);
  }

  @override
  Future<Either<Failure, void>> sharePhoto(String photoPath) async {
    try {
      final file = File(photoPath);
      if (!await file.exists()) {
        return left(const StorageFailure(message: 'Photo not found'));
      }

      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(photoPath)],
          subject: AppConstants.shareSubject,
        ),
      );

      if (result.status == ShareResultStatus.success ||
          result.status == ShareResultStatus.dismissed) {
        return right(null);
      }

      return left(const StorageFailure(message: 'Failed to share photo'));
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> copyToClipboard(String photoPath) async {
    try {
      final file = File(photoPath);
      if (!await file.exists()) {
        return left(const StorageFailure(message: 'Photo not found'));
      }

      await Clipboard.setData(ClipboardData(text: photoPath));

      return right(null);
    } on PlatformException catch (e) {
      return left(
        StorageFailure(message: e.message ?? 'Failed to copy to clipboard'),
      );
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }
}
