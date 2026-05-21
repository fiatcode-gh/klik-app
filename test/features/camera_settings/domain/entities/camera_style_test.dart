import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

void main() {
  group('CameraStyle', () {
    test('has 5 styles in expected order', () {
      expect(CameraStyle.values, [
        CameraStyle.s1_01,
        CameraStyle.s1_02,
        CameraStyle.s2_01,
        CameraStyle.s2_02,
        CameraStyle.s3_01,
      ]);
    });

    test('displayName returns the human label', () {
      expect(CameraStyle.s1_01.displayName, 'S1 01');
      expect(CameraStyle.s3_01.displayName, 'S3 01');
    });

    test('lutAssetPath points into assets/film_luts/', () {
      expect(
        CameraStyle.s1_01.lutAssetPath,
        'assets/film_luts/s1_01_velvia50.png',
      );
      expect(
        CameraStyle.s3_01.lutAssetPath,
        'assets/film_luts/s3_01_trix400.png',
      );
    });
  });
}
