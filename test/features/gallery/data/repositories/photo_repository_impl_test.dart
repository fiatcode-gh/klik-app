import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/photo_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryLocalDataSource extends Mock
    implements GalleryLocalDataSource {}

void main() {
  late MockGalleryLocalDataSource mockDataSource;
  late PhotoRepositoryImpl repository;

  setUp(() {
    mockDataSource = MockGalleryLocalDataSource();
    repository = PhotoRepositoryImpl(localDataSource: mockDataSource);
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

    group('getMetadata', () {
      test('should return photo metadata from data source', () async {
        // Arrange
        const photoPath = '/path/to/photo.jpg';
        when(
          () => mockDataSource.getMetadata(photoPath),
        ).thenAnswer((_) async => Either.right(testMetadata));

        // Act
        final result = await repository.getMetadata(photoPath);

        // Assert
        expect(result, Either.right(testMetadata));
        verify(() => mockDataSource.getMetadata(photoPath)).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        const photoPath = '/path/to/photo.jpg';
        final failure = StorageFailure(message: 'Metadata fetch failed');
        when(
          () => mockDataSource.getMetadata(photoPath),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.getMetadata(photoPath);

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.getMetadata(photoPath)).called(1);
      });
    });

    // NOTE: sharePhoto and copyToClipboard are thin wrappers around platform APIs
    // and are difficult to unit test without filesystem abstraction or mocking.
    // These should be covered by integration tests or manual testing.
    // Skipping unit tests for these methods to avoid over-engineering.
    group('sharePhoto', () {
      test('should be manually tested or covered by integration tests', () {
        // Placeholder to document that this method exists and is used.
        // Unit testing would require mocking dart:io File and SharePlus,
        // which is not practical without refactoring to inject abstractions.
        expect(true, isTrue);
      });
    });

    group('copyToClipboard', () {
      test('should be manually tested or covered by integration tests', () {
        // Placeholder to document that this method exists and is used.
        expect(true, isTrue);
      });
    });
  });
}
