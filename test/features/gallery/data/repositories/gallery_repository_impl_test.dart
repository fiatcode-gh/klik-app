import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/gallery_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryLocalDataSource extends Mock
    implements GalleryLocalDataSource {}

void main() {
  late MockGalleryLocalDataSource mockDataSource;
  late GalleryRepositoryImpl repository;

  setUp(() {
    mockDataSource = MockGalleryLocalDataSource();
    repository = GalleryRepositoryImpl(localDataSource: mockDataSource);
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

    group('getPhotos', () {
      test('should return list of photos', () async {
        // Arrange
        when(
          () => mockDataSource.getPhotos(),
        ).thenAnswer((_) async => Either.right(testPhotos));

        // Act
        final result = await repository.getPhotos();

        // Assert
        expect(result, Either.right(testPhotos));
        verify(() => mockDataSource.getPhotos()).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = StorageFailure(message: 'Failed to load photos');
        when(
          () => mockDataSource.getPhotos(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.getPhotos();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.getPhotos()).called(1);
      });
    });

    group('deletePhotos', () {
      test('should delete photos by ids', () async {
        // Arrange
        const photoIds = ['photo1', 'photo2'];
        when(
          () => mockDataSource.deletePhotos(photoIds),
        ).thenAnswer((_) async => Either.right(null));

        // Act
        final result = await repository.deletePhotos(photoIds);

        // Assert
        expect(result, Either.right(null));
        verify(() => mockDataSource.deletePhotos(photoIds)).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        const photoIds = ['photo1'];
        final failure = StorageFailure(message: 'Delete failed');
        when(
          () => mockDataSource.deletePhotos(photoIds),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.deletePhotos(photoIds);

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.deletePhotos(photoIds)).called(1);
      });
    });

    group('getPhotoById', () {
      test('should return single photo', () async {
        // Arrange
        when(
          () => mockDataSource.getPhotoById('photo1'),
        ).thenAnswer((_) async => Either.right(testPhotos.first));

        // Act
        final result = await repository.getPhotoById('photo1');

        // Assert
        expect(result, Either.right(testPhotos.first));
        verify(() => mockDataSource.getPhotoById('photo1')).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = StorageFailure(message: 'Photo not found');
        when(
          () => mockDataSource.getPhotoById('invalid'),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.getPhotoById('invalid');

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.getPhotoById('invalid')).called(1);
      });
    });

    group('refreshPhotos', () {
      test('should refresh photo list', () async {
        // Arrange
        when(
          () => mockDataSource.refreshPhotos(),
        ).thenAnswer((_) async => Either.right(null));

        // Act
        final result = await repository.refreshPhotos();

        // Assert
        expect(result, Either.right(null));
        verify(() => mockDataSource.refreshPhotos()).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = StorageFailure(message: 'Refresh failed');
        when(
          () => mockDataSource.refreshPhotos(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.refreshPhotos();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.refreshPhotos()).called(1);
      });
    });

    group('savePhoto', () {
      test('should return saved photo path', () async {
        // Arrange
        const sourcePath = '/temp/photo.jpg';
        const savedPath = '/gallery/photo.jpg';
        when(
          () => mockDataSource.savePhoto(sourcePath),
        ).thenAnswer((_) async => Either.right(savedPath));

        // Act
        final result = await repository.savePhoto(sourcePath);

        // Assert
        expect(result, Either.right(savedPath));
        verify(() => mockDataSource.savePhoto(sourcePath)).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = StorageFailure(message: 'Save failed');
        when(
          () => mockDataSource.savePhoto('/temp/photo.jpg'),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.savePhoto('/temp/photo.jpg');

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.savePhoto('/temp/photo.jpg')).called(1);
      });
    });
  });
}
