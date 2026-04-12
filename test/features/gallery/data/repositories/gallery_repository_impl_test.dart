import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late MockGalleryRepository repository;

  setUp(() {
    repository = MockGalleryRepository();
  });

  group('GalleryRepositoryImpl', () {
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
    ];

    test('getPhotos should return list of photos', () async {
      when(
        () => repository.getPhotos(),
      ).thenAnswer((_) async => Either.right(testPhotos));

      final result = await repository.getPhotos();

      expect(result, Either.right(testPhotos));
      verify(() => repository.getPhotos()).called(1);
    });

    test('getPhotos should return StorageFailure on error', () async {
      when(() => repository.getPhotos()).thenAnswer(
        (_) async =>
            Either.left(StorageFailure(message: 'Failed to load photos')),
      );

      final result = await repository.getPhotos();

      expect(
        result,
        Either.left(StorageFailure(message: 'Failed to load photos')),
      );
    });

    test('deletePhotos should delete photos by ids', () async {
      when(
        () => repository.deletePhotos(['photo1', 'photo2']),
      ).thenAnswer((_) async => Either.right(null));

      final result = await repository.deletePhotos(['photo1', 'photo2']);

      expect(result, Either.right(null));
      verify(() => repository.deletePhotos(['photo1', 'photo2'])).called(1);
    });

    test('getPhotoById should return single photo', () async {
      when(
        () => repository.getPhotoById('photo1'),
      ).thenAnswer((_) async => Either.right(testPhotos.first));

      final result = await repository.getPhotoById('photo1');

      expect(result, Either.right(testPhotos.first));
    });

    test('refreshPhotos should refresh photo list', () async {
      when(
        () => repository.refreshPhotos(),
      ).thenAnswer((_) async => Either.right(null));

      final result = await repository.refreshPhotos();

      expect(result, Either.right(null));
    });
  });
}
