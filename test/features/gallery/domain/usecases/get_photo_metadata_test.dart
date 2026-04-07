import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:klik/features/gallery/domain/usecases/get_photo_metadata.dart';
import 'package:mocktail/mocktail.dart';

class MockPhotoRepository extends Mock implements PhotoRepository {}

void main() {
  late GetPhotoMetadata usecase;
  late MockPhotoRepository mockRepository;

  setUp(() {
    mockRepository = MockPhotoRepository();
    usecase = GetPhotoMetadata(mockRepository);
  });

  group('GetPhotoMetadata', () {
    final testMetadata = PhotoMetadata(
      fileName: 'photo.jpg',
      dateTime: DateTime(2025, 4, 7),
      fileSizeBytes: 2000000,
      width: 1920,
      height: 1080,
      orientation: 1,
    );

    test('should get photo metadata', () async {
      when(
        () => mockRepository.getMetadata('/path/to/photo.jpg'),
      ).thenAnswer((_) async => Right(testMetadata));

      final result = await usecase('/path/to/photo.jpg');

      expect(result, Right(testMetadata));
      verify(() => mockRepository.getMetadata('/path/to/photo.jpg')).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return failure when metadata cannot be read', () async {
      when(() => mockRepository.getMetadata('/path/to/photo.jpg')).thenAnswer(
        (_) async =>
            const Left(StorageFailure(message: 'Failed to read metadata')),
      );

      final result = await usecase('/path/to/photo.jpg');

      expect(
        result,
        const Left<Failure, PhotoMetadata>(
          StorageFailure(message: 'Failed to read metadata'),
        ),
      );
      verify(() => mockRepository.getMetadata('/path/to/photo.jpg')).called(1);
    });
  });
}
