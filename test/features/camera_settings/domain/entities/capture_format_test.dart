import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

void main() {
  group('CaptureFormat', () {
    test('has exactly jpeg and raw', () {
      expect(CaptureFormat.values, [CaptureFormat.jpeg, CaptureFormat.raw]);
    });

    test('jpeg supports style application; raw does not', () {
      expect(CaptureFormat.jpeg.supportsStyleApplication, isTrue);
      expect(CaptureFormat.raw.supportsStyleApplication, isFalse);
    });
  });
}
