import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:klik/features/gallery/domain/usecases/share_photo.dart';
import 'package:mocktail/mocktail.dart';

class MockPhotoRepository extends Mock implements PhotoRepository {}

void main() {
  late SharePhoto usecase;
  late MockPhotoRepository mockRepository;

  setUp(() {
    mockRepository = MockPhotoRepository();
    usecase = SharePhoto(mockRepository);
  });

  group('SharePhoto', () {
    test('should share photo through repository', () async {
      when(
        () => mockRepository.sharePhoto('/path/to/photo.jpg'),
      ).thenAnswer((_) async => Either.right(null));

      final result = await usecase('/path/to/photo.jpg');

      expect(result, Either.right(null));
      verify(() => mockRepository.sharePhoto('/path/to/photo.jpg')).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return failure when share fails', () async {
      when(() => mockRepository.sharePhoto('/path/to/photo.jpg')).thenAnswer(
        (_) async =>
            Either.left(StorageFailure(message: 'Failed to share photo')),
      );

      final result = await usecase('/path/to/photo.jpg');

      expect(
        result,
        Either.left(StorageFailure(message: 'Failed to share photo')),
      );
      verify(() => mockRepository.sharePhoto('/path/to/photo.jpg')).called(1);
    });
  });
}
