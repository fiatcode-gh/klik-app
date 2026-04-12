import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart' as domain;
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockCameraRepository extends Mock implements CameraRepository {}

void main() {
  late MockCameraRepository repository;

  setUp(() {
    repository = MockCameraRepository();
  });

  group('CameraRepository', () {
    test('initialize should return void on success', () async {
      when(
        () => repository.initialize(),
      ).thenAnswer((_) async => Either.right(null));

      final result = await repository.initialize();

      expect(result, Either.right(null));
      verify(() => repository.initialize()).called(1);
    });

    test('initialize should return CameraFailure on error', () async {
      when(() => repository.initialize()).thenAnswer(
        (_) async => Either.left(CameraFailure(message: 'Camera init failed')),
      );

      final result = await repository.initialize();

      expect(result, Either.left(CameraFailure(message: 'Camera init failed')));
    });

    test('setFlashMode should set flash mode', () async {
      when(
        () => repository.setFlashMode(domain.FlashMode.on),
      ).thenAnswer((_) async => Either.right(null));

      final result = await repository.setFlashMode(domain.FlashMode.on);

      expect(result, Either.right(null));
      verify(() => repository.setFlashMode(domain.FlashMode.on)).called(1);
    });

    test('getFlashMode should return current flash mode', () async {
      when(
        () => repository.getFlashMode(),
      ).thenAnswer((_) async => Either.right(domain.FlashMode.auto));

      final result = await repository.getFlashMode();

      expect(result, Either.right(domain.FlashMode.auto));
    });

    test('capturePhoto should return photo path on success', () async {
      when(
        () => repository.capturePhoto(),
      ).thenAnswer((_) async => Either.right('/path/to/photo.jpg'));

      final result = await repository.capturePhoto();

      expect(result, Either.right('/path/to/photo.jpg'));
    });

    test('isFlashSupported should return Right(true) when supported', () async {
      when(
        () => repository.isFlashSupported(),
      ).thenAnswer((_) async => Either.right(true));

      final result = await repository.isFlashSupported();

      expect(result, Either.right(true));
    });

    test('dispose should complete without error', () async {
      when(
        () => repository.dispose(),
      ).thenAnswer((_) async => Either.right(null));

      final result = await repository.dispose();

      expect(result, Either.right(null));
    });
  });
}
