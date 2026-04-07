import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart';
import 'package:mocktail/mocktail.dart';

class MockCameraRepository extends Mock implements CameraRepository {}

void main() {
  late InitializeCamera usecase;
  late MockCameraRepository mockRepository;

  setUp(() {
    mockRepository = MockCameraRepository();
    usecase = InitializeCamera(mockRepository);
  });

  group('InitializeCamera', () {
    test('should initialize camera through repository', () async {
      when(
        () => mockRepository.initialize(),
      ).thenAnswer((_) async => const Right(null));

      final result = await usecase();

      expect(result, const Right<Failure, void>(null));
      verify(() => mockRepository.initialize()).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return CameraFailure when initialization fails', () async {
      when(() => mockRepository.initialize()).thenAnswer(
        (_) async => const Left(CameraFailure(message: 'Camera not available')),
      );

      final result = await usecase();

      expect(
        result,
        const Left<Failure, void>(
          CameraFailure(message: 'Camera not available'),
        ),
      );
      verify(() => mockRepository.initialize()).called(1);
    });
  });
}
