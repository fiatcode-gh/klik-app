import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/data/datasources/camera_local_data_source.dart';
import 'package:klik/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockCameraLocalDataSource extends Mock implements CameraLocalDataSource {}

void main() {
  late MockCameraLocalDataSource mockDataSource;
  late CameraRepositoryImpl repository;

  setUp(() {
    mockDataSource = MockCameraLocalDataSource();
    repository = CameraRepositoryImpl(localDataSource: mockDataSource);
  });

  group('CameraRepositoryImpl', () {
    group('initialize', () {
      test(
        'should return Either.right(null) when initialization succeeds',
        () async {
          // Arrange
          when(
            () => mockDataSource.initialize(),
          ).thenAnswer((_) async => Either.right(null));

          // Act
          final result = await repository.initialize();

          // Assert
          expect(result, Either.right(null));
          verify(() => mockDataSource.initialize()).called(1);
        },
      );

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = CameraFailure(message: 'Camera init failed');
        when(
          () => mockDataSource.initialize(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.initialize();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.initialize()).called(1);
      });
    });

    group('dispose', () {
      test('should return Either.right(null) when disposal succeeds', () async {
        // Arrange
        when(
          () => mockDataSource.dispose(),
        ).thenAnswer((_) async => Either.right(null));

        // Act
        final result = await repository.dispose();

        // Assert
        expect(result, Either.right(null));
        verify(() => mockDataSource.dispose()).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = CameraFailure(message: 'Dispose failed');
        when(
          () => mockDataSource.dispose(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.dispose();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.dispose()).called(1);
      });
    });

    group('setFlashMode', () {
      test('should return Either.right(null) when flash mode is set', () async {
        // Arrange
        when(
          () => mockDataSource.setFlashMode(FlashMode.on),
        ).thenAnswer((_) async => Either.right(null));

        // Act
        final result = await repository.setFlashMode(FlashMode.on);

        // Assert
        expect(result, Either.right(null));
        verify(() => mockDataSource.setFlashMode(FlashMode.on)).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = CameraFailure(message: 'Failed to set flash');
        when(
          () => mockDataSource.setFlashMode(FlashMode.auto),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.setFlashMode(FlashMode.auto);

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.setFlashMode(FlashMode.auto)).called(1);
      });
    });

    group('getFlashMode', () {
      test('should return current flash mode', () async {
        // Arrange
        when(
          () => mockDataSource.getFlashMode(),
        ).thenAnswer((_) async => Either.right(FlashMode.auto));

        // Act
        final result = await repository.getFlashMode();

        // Assert
        expect(result, Either.right(FlashMode.auto));
        verify(() => mockDataSource.getFlashMode()).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = CameraFailure(message: 'Failed to get flash mode');
        when(
          () => mockDataSource.getFlashMode(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.getFlashMode();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.getFlashMode()).called(1);
      });
    });

    group('capturePhoto', () {
      test('should return photo path on success', () async {
        // Arrange
        const testPath = '/path/to/photo.jpg';
        when(
          () => mockDataSource.capturePhoto(),
        ).thenAnswer((_) async => Either.right(testPath));

        // Act
        final result = await repository.capturePhoto();

        // Assert
        expect(result, Either.right(testPath));
        verify(() => mockDataSource.capturePhoto()).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = CameraFailure(message: 'Capture failed');
        when(
          () => mockDataSource.capturePhoto(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.capturePhoto();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.capturePhoto()).called(1);
      });
    });

    group('isFlashSupported', () {
      test('should return flash support status', () async {
        // Arrange
        when(
          () => mockDataSource.isFlashSupported(),
        ).thenAnswer((_) async => Either.right(true));

        // Act
        final result = await repository.isFlashSupported();

        // Assert
        expect(result, Either.right(true));
        verify(() => mockDataSource.isFlashSupported()).called(1);
      });

      test('should propagate failure from data source', () async {
        // Arrange
        final failure = CameraFailure(message: 'Check failed');
        when(
          () => mockDataSource.isFlashSupported(),
        ).thenAnswer((_) async => Either.left(failure));

        // Act
        final result = await repository.isFlashSupported();

        // Assert
        expect(result, Either.left(failure));
        verify(() => mockDataSource.isFlashSupported()).called(1);
      });
    });
  });
}
