import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';

void main() {
  group('PhotoMetadata', () {
    test('should format file size in bytes', () {
      final metadata = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 512,
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(metadata.fileSizeFormatted, '512 B');
    });

    test('should format file size in kilobytes', () {
      final metadata = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 2048,
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(metadata.fileSizeFormatted, '2.0 KB');
    });

    test('should format file size in megabytes', () {
      final metadata = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 3145728,
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(metadata.fileSizeFormatted, '3.0 MB');
    });

    test('should format resolution correctly', () {
      final metadata = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000000,
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(metadata.resolutionFormatted, '1920x1080');
    });

    test('should return correct orientation labels', () {
      final normal = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000,
        width: 100,
        height: 100,
        orientation: 1,
      );
      expect(normal.orientationLabel, 'Normal');

      final rotated180 = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000,
        width: 100,
        height: 100,
        orientation: 3,
      );
      expect(rotated180.orientationLabel, 'Rotated 180°');

      final rotated90 = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000,
        width: 100,
        height: 100,
        orientation: 6,
      );
      expect(rotated90.orientationLabel, 'Rotated 90° CW');

      final rotated270 = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000,
        width: 100,
        height: 100,
        orientation: 8,
      );
      expect(rotated270.orientationLabel, 'Rotated 270° CW');
    });

    test('should be equatable', () {
      final metadata1 = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000000,
        width: 1920,
        height: 1080,
        orientation: 1,
      );
      final metadata2 = PhotoMetadata(
        fileName: 'test.jpg',
        dateTime: DateTime(2025, 4, 7),
        fileSizeBytes: 1000000,
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(metadata1, equals(metadata2));
    });
  });
}
