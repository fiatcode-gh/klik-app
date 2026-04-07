import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart';
import 'package:mocktail/mocktail.dart';

class MockCameraRepository extends Mock implements CameraRepository {}

void main() {
  late SetFlashMode usecase;
  late MockCameraRepository mockRepository;

  setUp(() {
    mockRepository = MockCameraRepository();
    usecase = SetFlashMode(mockRepository);
  });

  group('SetFlashMode', () {
    test('should set flash mode on', () async {
      when(
        () => mockRepository.setFlashMode(FlashMode.on),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase(FlashMode.on);

      expect(result, const Right<Failure, void>(null));
      verify(() => mockRepository.setFlashMode(FlashMode.on)).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should set flash mode off', () async {
      when(
        () => mockRepository.setFlashMode(FlashMode.off),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase(FlashMode.off);

      expect(result, const Right<Failure, void>(null));
      verify(() => mockRepository.setFlashMode(FlashMode.off)).called(1);
    });

    test('should set flash mode auto', () async {
      when(
        () => mockRepository.setFlashMode(FlashMode.auto),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase(FlashMode.auto);

      expect(result, const Right<Failure, void>(null));
      verify(() => mockRepository.setFlashMode(FlashMode.auto)).called(1);
    });

    test('should return CameraFailure when setting flash mode fails', () async {
      when(() => mockRepository.setFlashMode(FlashMode.on)).thenAnswer(
        (_) async => const Left(CameraFailure(message: 'Flash not supported')),
      );

      final result = await usecase(FlashMode.on);

      expect(
        result,
        const Left<Failure, void>(
          CameraFailure(message: 'Flash not supported'),
        ),
      );
    });
  });
}
