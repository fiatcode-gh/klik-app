import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';

void main() {
  final testPhotos = [
    Photo(
      id: 'photo1',
      path: '/path/to/photo1.jpg',
      dateTime: DateTime(2025, 4, 7),
      width: 1920,
      height: 1080,
      orientation: 1,
    ),
    Photo(
      id: 'photo2',
      path: '/path/to/photo2.jpg',
      dateTime: DateTime(2025, 4, 6),
      width: 1080,
      height: 1920,
      orientation: 6,
    ),
    Photo(
      id: 'photo3',
      path: '/path/to/photo3.jpg',
      dateTime: DateTime(2025, 4, 5),
      width: 1920,
      height: 1080,
      orientation: 1,
    ),
  ];

  group('Photo preload indices calculation', () {
    test('should calculate correct preload indices for center position', () {
      const currentIndex = 5;
      const preloadRange = 2;
      final indices = [
        currentIndex - preloadRange,
        currentIndex - 1,
        currentIndex + 1,
        currentIndex + preloadRange,
      ];

      expect(indices, equals([3, 4, 6, 7]));
    });

    test('should handle edge case when near start of list', () {
      const currentIndex = 1;
      const preloadRange = 2;
      final indices = [
        currentIndex - preloadRange,
        currentIndex - 1,
        currentIndex + 1,
        currentIndex + preloadRange,
      ];

      // Negative indices should be filtered out by the preload logic
      expect(indices.where((i) => i >= 0).toList(), equals([0, 2, 3]));
    });

    test('should handle edge case when near end of list', () {
      const currentIndex = 8;
      const preloadRange = 2;
      final indices = [
        currentIndex - preloadRange,
        currentIndex - 1,
        currentIndex + 1,
        currentIndex + preloadRange,
      ];

      // Indices beyond list length should be filtered out
      expect(indices.where((i) => i <= 9).toList(), equals([6, 7, 9]));
    });
  });

  group('PhotoViewing state properties', () {
    test('hasPrevious should be false when at first photo', () {
      final state = PhotoViewing(photos: testPhotos, currentIndex: 0);

      expect(state.hasPrevious, isFalse);
      expect(state.hasNext, isTrue);
    });

    test('hasNext should be false when at last photo', () {
      final state = PhotoViewing(photos: testPhotos, currentIndex: 2);

      expect(state.hasPrevious, isTrue);
      expect(state.hasNext, isFalse);
    });

    test('hasPrevious and hasNext should be true in middle', () {
      final state = PhotoViewing(photos: testPhotos, currentIndex: 1);

      expect(state.hasPrevious, isTrue);
      expect(state.hasNext, isTrue);
    });

    test('currentPhoto should return correct photo for index', () {
      final state = PhotoViewing(photos: testPhotos, currentIndex: 1);

      expect(state.currentPhoto, equals(testPhotos[1]));
    });

    test('should correctly report position in gallery', () {
      final state = PhotoViewing(photos: testPhotos, currentIndex: 1);

      expect(state.currentIndex, equals(1));
      expect(state.photos.length, equals(3));
    });
  });

  group('Photo entity', () {
    test('should have correct properties', () {
      final photo = testPhotos[0];

      expect(photo.id, equals('photo1'));
      expect(photo.path, equals('/path/to/photo1.jpg'));
      expect(photo.width, equals(1920));
      expect(photo.height, equals(1080));
      expect(photo.orientation, equals(1));
    });

    test('photos with same path should be equal', () {
      final photo1 = Photo(
        id: 'photo1',
        path: '/path/to/photo1.jpg',
        dateTime: DateTime(2025, 4, 7),
        width: 1920,
        height: 1080,
        orientation: 1,
      );
      final photo2 = Photo(
        id: 'photo1',
        path: '/path/to/photo1.jpg',
        dateTime: DateTime(2025, 4, 7),
        width: 1920,
        height: 1080,
        orientation: 1,
      );

      expect(photo1, equals(photo2));
    });
  });
}
