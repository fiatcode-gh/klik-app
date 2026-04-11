import 'package:dartz/dartz.dart';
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
      ).thenAnswer((_) async => const Right(null));

      final result = await repository.initialize();

      expect(result, const Right<Failure, void>(null));
      verify(() => repository.initialize()).called(1);
    });

    test('initialize should return CameraFailure on error', () async {
      when(() => repository.initialize()).thenAnswer(
        (_) async => const Left(CameraFailure(message: 'Camera init failed')),
      );

      final result = await repository.initialize();

      expect(
        result,
        const Left<Failure, void>(CameraFailure(message: 'Camera init failed')),
      );
    });

    test('setFlashMode should set flash mode', () async {
      when(
        () => repository.setFlashMode(domain.FlashMode.on),
      ).thenAnswer((_) async => const Right(null));

      final result = await repository.setFlashMode(domain.FlashMode.on);

      expect(result, const Right<Failure, void>(null));
      verify(() => repository.setFlashMode(domain.FlashMode.on)).called(1);
    });

    test('getFlashMode should return current flash mode', () async {
      when(
        () => repository.getFlashMode(),
      ).thenAnswer((_) async => const Right(domain.FlashMode.auto));

      final result = await repository.getFlashMode();

      expect(
        result,
        const Right<Failure, domain.FlashMode>(domain.FlashMode.auto),
      );
    });

    test('capturePhoto should return photo path on success', () async {
      when(
        () => repository.capturePhoto(),
      ).thenAnswer((_) async => const Right('/path/to/photo.jpg'));

      final result = await repository.capturePhoto();

      expect(result, const Right<Failure, String>('/path/to/photo.jpg'));
    });

    test('isFlashSupported should return Right(true) when supported', () async {
      when(
        () => repository.isFlashSupported(),
      ).thenAnswer((_) async => const Right(true));

      final result = await repository.isFlashSupported();

      expect(result, const Right<Failure, bool>(true));
    });

    test('dispose should complete without error', () async {
      when(
        () => repository.dispose(),
      ).thenAnswer((_) async => const Right(null));

      final result = await repository.dispose();

      expect(result, const Right<Failure, void>(null));
    });
  });
}
