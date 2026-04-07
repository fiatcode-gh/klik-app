import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/capture_photo.dart';
import 'package:mocktail/mocktail.dart';

class MockCameraRepository extends Mock implements CameraRepository {}

void main() {
  late CapturePhoto usecase;
  late MockCameraRepository mockRepository;

  setUp(() {
    mockRepository = MockCameraRepository();
    usecase = CapturePhoto(mockRepository);
  });

  group('CapturePhoto', () {
    test('should capture photo and return path', () async {
      const testPath = '/path/to/photo.jpg';
      when(
        () => mockRepository.capturePhoto(),
      ).thenAnswer((_) async => const Right(testPath));

      final result = await usecase();

      expect(result, const Right<Failure, String>(testPath));
      verify(() => mockRepository.capturePhoto()).called(1);
      verifyNoMoreInteractions(mockRepository);
    });

    test('should return CameraFailure when capture fails', () async {
      when(() => mockRepository.capturePhoto()).thenAnswer(
        (_) async => const Left(CameraFailure(message: 'Capture failed')),
      );

      final result = await usecase();

      expect(
        result,
        const Left<Failure, String>(CameraFailure(message: 'Capture failed')),
      );
      verify(() => mockRepository.capturePhoto()).called(1);
    });
  });
}
