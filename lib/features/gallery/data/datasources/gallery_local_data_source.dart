import 'dart:io';
import 'package:fpdart/fpdart.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:klik/core/constants/app_constants.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/data/datasources/photo_manager_facade.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/utils/photo_sort_utils.dart';

class GalleryLocalDataSource {
  final PhotoManagerFacade _photoManager;

  GalleryLocalDataSource({PhotoManagerFacade? photoManager})
    : _photoManager = photoManager ?? PhotoManagerFacade();

  Future<Either<Failure, List<Photo>>> getPhotos() async {
    try {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.hasAccess) {
        return left(PermissionFailure(message: 'Permission denied'));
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
        return right([]);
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

      return right(sortPhotosByDateDescending(photos));
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> deletePhotos(List<String> photoIds) async {
    try {
      await PhotoManager.editor.deleteWithIds(photoIds);
      return right(null);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, Photo>> getPhotoById(String id) async {
    try {
      final AssetEntity? asset = await AssetEntity.fromId(id);

      if (asset == null) {
        return left(StorageFailure(message: 'Photo not found'));
      }

      final file = await asset.file;
      if (file == null) {
        return left(StorageFailure(message: 'Photo file not accessible'));
      }

      final Photo photo = Photo(
        id: asset.id,
        path: file.path,
        dateTime: asset.createDateTime,
        width: asset.width,
        height: asset.height,
        orientation: _getOrientationFromWidthHeight(asset.width, asset.height),
      );

      return right(photo);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, String>> savePhoto(
    String sourcePath, {
    String? filename,
  }) async {
    try {
      if (!await _photoManager.hasAccess()) {
        return left(PermissionFailure(message: 'Storage permission denied'));
      }

      final fileName = resolveFileName(filename: filename);

      // Deterministic filenames come from recovery re-saves; MediaStore
      // inserts never overwrite, so re-saving would duplicate the photo.
      if (filename != null) {
        final existingPath = await _photoManager.findSavedPhotoPath(fileName);
        if (existingPath != null) return right(existingPath);
      }

      final savedPath = await _photoManager.saveImage(
        sourcePath,
        title: fileName,
        relativePath: 'DCIM/${AppConstants.albumName}',
      );

      if (savedPath == null || savedPath.isEmpty) {
        return left(StorageFailure(message: 'Failed to save photo'));
      }

      return right(savedPath);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  @visibleForTesting
  static String resolveFileName({String? filename, DateTime? now}) {
    if (filename != null) return filename;
    final ts = (now ?? DateTime.now())
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    return '${AppConstants.photoFilePrefix}_$ts.jpg';
  }

  Future<Either<Failure, void>> refreshPhotos() async {
    try {
      await PhotoManager.requestPermissionExtend();
      return right(null);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, PhotoMetadata>> getMetadata(String photoPath) async {
    try {
      final file = File(photoPath);
      if (!await file.exists()) {
        return left(StorageFailure(message: 'Photo not found'));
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

      return right(metadata);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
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
