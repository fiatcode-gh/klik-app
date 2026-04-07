import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/usecases/delete_photos.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late DeletePhotos usecase;
  late MockGalleryRepository mockRepository;

  setUp(() {
    mockRepository = MockGalleryRepository();
    usecase = DeletePhotos(mockRepository);
  });

  group('DeletePhotos', () {
    test('should delete photos by ids', () async {
      when(
        () => mockRepository.deletePhotos(['photo1', 'photo2']),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase(['photo1', 'photo2']);

      expect(result, const Right<Failure, void>(null));
      verify(() => mockRepository.deletePhotos(['photo1', 'photo2'])).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return StorageFailure when delete fails', () async {
      when(() => mockRepository.deletePhotos(['photo1'])).thenAnswer(
        (_) async =>
            const Left(StorageFailure(message: 'Failed to delete photo')),
      );

      final result = await usecase(['photo1']);

      expect(
        result,
        const Left<Failure, void>(
          StorageFailure(message: 'Failed to delete photo'),
        ),
      );
      verify(() => mockRepository.deletePhotos(['photo1'])).called(1);
    });

    test('should handle empty list', () async {
      when(
        () => mockRepository.deletePhotos([]),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase([]);

      expect(result, const Right<Failure, void>(null));
      verify(() => mockRepository.deletePhotos([])).called(1);
    });
  });
}
