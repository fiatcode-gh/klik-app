import 'package:photo_manager/photo_manager.dart';

/// Thin wrapper around the [PhotoManager] static API so that
/// [GalleryLocalDataSource.savePhoto] logic can be unit tested.
class PhotoManagerFacade {
  Future<bool> hasAccess() async {
    final PermissionState ps = await PhotoManager.requestPermissionExtend();
    return ps.hasAccess;
  }

  /// Returns the file path of an already-saved photo whose display name
  /// matches [fileName] (with or without an extension appended by
  /// MediaStore), or null if none exists.
  Future<String?> findSavedPhotoPath(String fileName) async {
    final filter = CustomFilter.sql(
      where:
          "${CustomColumns.android.displayName} = '$fileName' "
          "OR ${CustomColumns.android.displayName} LIKE '$fileName.%'",
    );
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      onlyAll: true,
      filterOption: filter,
    );
    if (paths.isEmpty) return null;
    final assets = await paths.first.getAssetListRange(start: 0, end: 1);
    if (assets.isEmpty) return null;
    final file = await assets.first.file;
    return file?.path;
  }

  /// Saves the image at [sourcePath] into MediaStore. Returns the saved
  /// file path, or an empty string if the path could not be resolved.
  /// Throws if the insert fails.
  Future<String?> saveImage(
    String sourcePath, {
    required String title,
    required String relativePath,
  }) async {
    final entity = await PhotoManager.editor.saveImageWithPath(
      sourcePath,
      title: title,
      relativePath: relativePath,
    );
    final file = await entity.file;
    return file?.path ?? '';
  }
}
