import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/utils/photo_sort_utils.dart';

void main() {
  group('sortPhotosByDateDescending', () {
    test('should sort photos by dateTime descending (newest first)', () {
      // Arrange
      final photos = [
        Photo(
          id: '1',
          path: '/path1.jpg',
          dateTime: DateTime(2025, 4, 5),
          width: 100,
          height: 100,
          orientation: 1,
        ),
        Photo(
          id: '2',
          path: '/path2.jpg',
          dateTime: DateTime(2025, 4, 7),
          width: 100,
          height: 100,
          orientation: 1,
        ),
        Photo(
          id: '3',
          path: '/path3.jpg',
          dateTime: DateTime(2025, 4, 6),
          width: 100,
          height: 100,
          orientation: 1,
        ),
      ];

      // Act
      final sorted = sortPhotosByDateDescending(photos);

      // Assert
      expect(sorted[0].dateTime, DateTime(2025, 4, 7));
      expect(sorted[1].dateTime, DateTime(2025, 4, 6));
      expect(sorted[2].dateTime, DateTime(2025, 4, 5));
    });

    test('should return empty list when input is empty', () {
      // Arrange
      final photos = <Photo>[];

      // Act
      final sorted = sortPhotosByDateDescending(photos);

      // Assert
      expect(sorted, isEmpty);
    });

    test('should not modify original list (returns new list)', () {
      // Arrange
      final original = [
        Photo(
          id: '1',
          path: '/path1.jpg',
          dateTime: DateTime(2025, 4, 5),
          width: 100,
          height: 100,
          orientation: 1,
        ),
      ];

      // Act
      final sorted = sortPhotosByDateDescending(original);

      // Assert
      expect(sorted, isNot(same(original))); // Different list instance
      expect(sorted.length, original.length);
    });
  });
}
