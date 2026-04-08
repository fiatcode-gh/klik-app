import 'dart:io';

class FileUtils {
  FileUtils._();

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
