import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/usecases/get_photos.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late GetPhotos usecase;
  late MockGalleryRepository mockRepository;

  setUp(() {
    mockRepository = MockGalleryRepository();
    usecase = GetPhotos(mockRepository);
  });

  group('GetPhotos', () {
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

    test('should get list of photos from repository', () async {
      when(
        () => mockRepository.getPhotos(),
      ).thenAnswer((_) async => Right(testPhotos));

      final result = await usecase();

      expect(result, Right(testPhotos));
      verify(() => mockRepository.getPhotos()).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return StorageFailure when repository fails', () async {
      when(() => mockRepository.getPhotos()).thenAnswer(
        (_) async =>
            const Left(StorageFailure(message: 'Failed to load photos')),
      );

      final result = await usecase();

      expect(
        result,
        const Left<Failure, List<Photo>>(
          StorageFailure(message: 'Failed to load photos'),
        ),
      );
      verify(() => mockRepository.getPhotos()).called(1);
    });

    test('should return empty list when no photos exist', () async {
      when(
        () => mockRepository.getPhotos(),
      ).thenAnswer((_) async => const Right([]));

      final result = await usecase();

      expect(result, const Right<Failure, List<Photo>>([]));
      verify(() => mockRepository.getPhotos()).called(1);
    });
  });
}
