import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:klik/core/constants/app_constants.dart';

class FileUtils {
  FileUtils._();

  static Future<Directory> get appDirectory async {
    final Directory? externalDir = await getExternalStorageDirectory();

    if (externalDir == null) {
      throw Exception('External storage not available');
    }

    final String dcimPath = '${externalDir.parent.path}/DCIM/${AppConstants.albumName}';
    final Directory appDir = Directory(dcimPath);

    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }

    return appDir;
  }

  static Future<String> generatePhotoPath() async {
    final Directory dir = await appDirectory;
    final DateTime now = DateTime.now();
    final String timestamp = now
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    return '${dir.path}/${AppConstants.photoFilePrefix}_$timestamp.jpg';
  }

  static Future<bool> exists(String path) async {
    final File file = File(path);
    return file.exists();
  }

  static Future<void> delete(String path) async {
    final File file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  static Future<int> getFileSize(String path) async {
    final File file = File(path);
    if (await file.exists()) {
      return file.length();
    }
    return 0;
  }
}
