import 'dart:io';
import 'package:dartz/dartz.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:exif/exif.dart';
import 'package:klik/core/constants/app_constants.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/utils/photo_sort_utils.dart';

class GalleryLocalDataSource {
  Future<Either<Failure, List<Photo>>> getPhotos() async {
    try {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.hasAccess) {
        return const Left(PermissionFailure(message: 'Permission denied'));
      }

      final List<AssetPathEntity> albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: false,
      );

      AssetPathEntity? klikAlbum;
      for (final album in albums) {
        if (album.name == AppConstants.albumName) {
          klikAlbum = album;
          break;
        }
      }

      if (klikAlbum == null) {
        return const Right([]);
      }

      final List<AssetEntity> assets = await klikAlbum.getAssetListRange(
        start: 0,
        end: AppConstants.galleryPageSize,
      );

      final List<Photo> photos = [];
      for (final asset in assets) {
        final file = await asset.file;
        if (file == null) continue;

        final photo = Photo(
          id: asset.id,
          path: file.path,
          dateTime: asset.createDateTime,
          width: asset.width,
          height: asset.height,
          orientation: _getOrientationFromWidthHeight(
            asset.width,
            asset.height,
          ),
        );
        photos.add(photo);
      }

      // Sort by creation date descending (newest first)
      return Right(sortPhotosByDateDescending(photos));
    } catch (e) {
      return Left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> deletePhotos(List<String> photoIds) async {
    try {
      await PhotoManager.editor.deleteWithIds(photoIds);
      return const Right(null);
    } catch (e) {
      return Left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, Photo>> getPhotoById(String id) async {
    try {
      final AssetEntity? asset = await AssetEntity.fromId(id);

      if (asset == null) {
        return const Left(StorageFailure(message: 'Photo not found'));
      }

      final file = await asset.file;
      if (file == null) {
        return const Left(StorageFailure(message: 'Photo file not accessible'));
      }

      final Photo photo = Photo(
        id: asset.id,
        path: file.path,
        dateTime: asset.createDateTime,
        width: asset.width,
        height: asset.height,
        orientation: _getOrientationFromWidthHeight(asset.width, asset.height),
      );

      return Right(photo);
    } catch (e) {
      return Left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, String>> savePhoto(String sourcePath) async {
    try {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.hasAccess) {
        return const Left(
          PermissionFailure(message: 'Storage permission denied'),
        );
      }

      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final fileName = '${AppConstants.photoFilePrefix}_$timestamp.jpg';

      final AssetEntity? entity = await PhotoManager.editor.saveImageWithPath(
        sourcePath,
        title: fileName,
        relativePath: 'DCIM/${AppConstants.albumName}',
      );

      if (entity == null) {
        return const Left(StorageFailure(message: 'Failed to save photo'));
      }

      final file = await entity.file;
      return Right(file?.path ?? '');
    } catch (e) {
      return Left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> refreshPhotos() async {
    try {
      await PhotoManager.requestPermissionExtend();
      return const Right(null);
    } catch (e) {
      return Left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, PhotoMetadata>> getMetadata(String photoPath) async {
    try {
      final file = File(photoPath);
      if (!await file.exists()) {
        return const Left(StorageFailure(message: 'Photo not found'));
      }

      final bytes = await file.readAsBytes();
      final data = await readExifFromBytes(bytes);

      int orientation = 1;
      if (data.containsKey('Image Orientation')) {
        final tag = data['Image Orientation'];
        if (tag != null) {
          orientation = tag.values.firstAsInt();
        }
      }

      final stat = await file.stat();

      final metadata = PhotoMetadata(
        fileName: photoPath.split('/').last,
        dateTime: stat.modified,
        fileSizeBytes: stat.size,
        width: _extractWidth(data) ?? 0,
        height: _extractHeight(data) ?? 0,
        orientation: orientation,
      );

      return Right(metadata);
    } catch (e) {
      return Left(StorageFailure(message: e.toString()));
    }
  }

  int _getOrientationFromWidthHeight(int width, int height) {
    if (width > height) {
      return 1;
    } else if (height > width) {
      return 6;
    }
    return 1;
  }

  int? _extractWidth(Map<String, IfdTag> data) {
    if (data.containsKey('EXIF ImageWidth')) {
      final tag = data['EXIF ImageWidth'];
      if (tag != null) {
        final value = tag.values.firstAsInt();
        return value == 0 ? null : value;
      }
    }
    return null;
  }

  int? _extractHeight(Map<String, IfdTag> data) {
    if (data.containsKey('EXIF ImageLength')) {
      final tag = data['EXIF ImageLength'];
      if (tag != null) {
        final value = tag.values.firstAsInt();
        return value == 0 ? null : value;
      }
    }
    return null;
  }
}
