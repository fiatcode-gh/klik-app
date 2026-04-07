import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:klik/features/gallery/domain/usecases/copy_photo_to_clipboard.dart';
import 'package:mocktail/mocktail.dart';

class MockPhotoRepository extends Mock implements PhotoRepository {}

void main() {
  late CopyPhotoToClipboard usecase;
  late MockPhotoRepository mockRepository;

  setUp(() {
    mockRepository = MockPhotoRepository();
    usecase = CopyPhotoToClipboard(mockRepository);
  });

  group('CopyPhotoToClipboard', () {
    test('should copy photo to clipboard through repository', () async {
      when(
        () => mockRepository.copyToClipboard('/path/to/photo.jpg'),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase('/path/to/photo.jpg');

      expect(result, const Right<Failure, void>(null));
      verify(
        () => mockRepository.copyToClipboard('/path/to/photo.jpg'),
      ).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return failure when copy fails', () async {
      when(
        () => mockRepository.copyToClipboard('/path/to/photo.jpg'),
      ).thenAnswer(
        (_) async =>
            const Left(StorageFailure(message: 'Failed to copy to clipboard')),
      );

      final result = await usecase('/path/to/photo.jpg');

      expect(
        result,
        const Left<Failure, void>(
          StorageFailure(message: 'Failed to copy to clipboard'),
        ),
      );
      verify(
        () => mockRepository.copyToClipboard('/path/to/photo.jpg'),
      ).called(1);
    });
  });
}
