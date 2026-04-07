import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';

void main() {
  group('Photo', () {
    final testPhoto = Photo(
      id: 'test-id',
      path: '/path/to/photo.jpg',
      dateTime: DateTime(2025, 4, 7),
      width: 1920,
      height: 1080,
      orientation: 1,
    );

    test('should identify landscape orientation', () {
      expect(testPhoto.isLandscape, true);
    });

    test('should identify portrait orientation', () {
      final portraitPhoto = testPhoto.copyWith(width: 1080, height: 1920);
      expect(portraitPhoto.isLandscape, false);
    });

    test('should calculate correct aspect ratio for 16:9', () {
      final photo = Photo(
        id: 'test',
        path: '/path.jpg',
        dateTime: DateTime.now(),
        width: 1920,
        height: 1080,
        orientation: 1,
      );
      expect(photo.aspectRatio, '16:9');
    });

    test('should calculate correct aspect ratio for 4:3', () {
      final photo = Photo(
        id: 'test',
        path: '/path.jpg',
        dateTime: DateTime.now(),
        width: 4000,
        height: 3000,
        orientation: 1,
      );
      expect(photo.aspectRatio, '4:3');
    });

    test('copyWith should preserve unchanged values', () {
      final updatedPhoto = testPhoto.copyWith(orientation: 6);

      expect(updatedPhoto.id, testPhoto.id);
      expect(updatedPhoto.path, testPhoto.path);
      expect(updatedPhoto.dateTime, testPhoto.dateTime);
      expect(updatedPhoto.width, testPhoto.width);
      expect(updatedPhoto.height, testPhoto.height);
      expect(updatedPhoto.orientation, 6);
    });

    test('should be equatable', () {
      final photo1 = Photo(
        id: 'test',
        path: '/path.jpg',
        dateTime: DateTime(2025, 4, 7),
        width: 1920,
        height: 1080,
        orientation: 1,
      );
      final photo2 = Photo(
        id: 'test',
        path: '/path.jpg',
        dateTime: DateTime(2025, 4, 7),
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(photo1, equals(photo2));
    });
  });
}
