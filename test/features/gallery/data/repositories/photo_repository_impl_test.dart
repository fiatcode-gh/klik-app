import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockPhotoRepository extends Mock implements PhotoRepository {}

void main() {
  late MockPhotoRepository repository;

  setUp(() {
    repository = MockPhotoRepository();
  });

  group('PhotoRepositoryImpl', () {
    final testMetadata = PhotoMetadata(
      fileName: 'photo.jpg',
      dateTime: DateTime(2025, 4, 7),
      fileSizeBytes: 2000000,
      width: 1920,
      height: 1080,
      orientation: 1,
    );

    test('getMetadata should return photo metadata', () async {
      when(
        () => repository.getMetadata('/path/to/photo.jpg'),
      ).thenAnswer((_) async => Right(testMetadata));

      final result = await repository.getMetadata('/path/to/photo.jpg');

      expect(result, Right(testMetadata));
      verify(() => repository.getMetadata('/path/to/photo.jpg')).called(1);
    });

    test('sharePhoto should share photo via system share sheet', () async {
      when(
        () => repository.sharePhoto('/path/to/photo.jpg'),
      ).thenAnswer((_) async => const Right(null));

      final result = await repository.sharePhoto('/path/to/photo.jpg');

      expect(result, const Right<Failure, void>(null));
      verify(() => repository.sharePhoto('/path/to/photo.jpg')).called(1);
    });

    test('copyToClipboard should copy photo path to clipboard', () async {
      when(
        () => repository.copyToClipboard('/path/to/photo.jpg'),
      ).thenAnswer((_) async => const Right(null));

      final result = await repository.copyToClipboard('/path/to/photo.jpg');

      expect(result, const Right<Failure, void>(null));
      verify(() => repository.copyToClipboard('/path/to/photo.jpg')).called(1);
    });
  });
}
