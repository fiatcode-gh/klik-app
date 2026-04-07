import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/utils/file_utils.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockPathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  @override
  Future<String> getExternalStoragePath() async {
    return '/tmp/storage/emulated/0/Android/data/dev.fiatcode.klik/files';
  }

  @override
  Future<String?> getExternalStorageDirectory() async {
    return '/tmp/storage/emulated/0/Android/data/dev.fiatcode.klik/files';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PathProviderPlatform.instance = MockPathProviderPlatform();
  });

  group('FileUtils', () {
    test('appDirectory should create Klik folder in DCIM', () async {
      final Directory dir = await FileUtils.appDirectory;

      expect(dir.path, contains('DCIM'));
      expect(dir.path, contains('Klik'));
    });

    test(
      'generatePhotoPath should return path with Klik prefix and jpg extension',
      () async {
        final String path = await FileUtils.generatePhotoPath();

        expect(path, contains('Klik_'));
        expect(path, endsWith('.jpg'));
      },
    );

    test('generatePhotoPath should include timestamp in filename', () async {
      final String path = await FileUtils.generatePhotoPath();

      expect(path, contains('-'));
    });
  });
}
