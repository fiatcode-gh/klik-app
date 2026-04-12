import 'package:bloc_test/bloc_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/capture_photo.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/dispose_camera.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/save_photo.dart'
    as usecase;
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';
import 'package:mocktail/mocktail.dart';

class MockInitializeCamera extends Mock implements usecase.InitializeCamera {}

class MockCapturePhoto extends Mock implements usecase.CapturePhoto {}

class MockSetFlashMode extends Mock implements usecase.SetFlashMode {}

class MockDisposeCamera extends Mock implements usecase.DisposeCamera {}

class MockSavePhoto extends Mock implements usecase.SavePhoto {}

class MockCameraControllerProvider extends Mock
    implements CameraControllerProvider {}

class MockCameraRepository extends Mock implements CameraRepository {}

void main() {
  late CameraBloc bloc;
  late MockInitializeCamera mockInitializeCamera;
  late MockCapturePhoto mockCapturePhoto;
  late MockSetFlashMode mockSetFlashMode;
  late MockDisposeCamera mockDisposeCamera;
  late MockSavePhoto mockSavePhoto;
  late MockCameraControllerProvider mockControllerProvider;
  late MockCameraRepository mockCameraRepository;

  setUp(() {
    mockInitializeCamera = MockInitializeCamera();
    mockCapturePhoto = MockCapturePhoto();
    mockSetFlashMode = MockSetFlashMode();
    mockDisposeCamera = MockDisposeCamera();
    mockSavePhoto = MockSavePhoto();
    mockControllerProvider = MockCameraControllerProvider();
    mockCameraRepository = MockCameraRepository();
    when(() => mockControllerProvider.controller).thenReturn(null);
    bloc = CameraBloc(
      initializeCamera: mockInitializeCamera,
      capturePhoto: mockCapturePhoto,
      setFlashMode: mockSetFlashMode,
      disposeCamera: mockDisposeCamera,
      savePhoto: mockSavePhoto,
      controllerProvider: mockControllerProvider,
      cameraRepository: mockCameraRepository,
    );
  });

  tearDown(() {
    bloc.close();
  });

  group('CameraBloc', () {
    blocTest<CameraBloc, CameraState>(
      'should emit [CameraInitializing, CameraReady] with flash support when initialization succeeds',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => Either.right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => Either.right(true));
        return bloc;
      },
      act: (bloc) => bloc.add(const InitializeCameraEvent()),
      expect: () => [
        const CameraInitializing(),
        const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      ],
      verify: (_) {
        verify(() => mockInitializeCamera()).called(1);
        verify(() => mockCameraRepository.isFlashSupported()).called(1);
      },
    );

    blocTest<CameraBloc, CameraState>(
      'should emit [CameraInitializing, CameraError] when initialization fails',
      build: () {
        when(() => mockInitializeCamera()).thenAnswer(
          (_) async =>
              Either.left(CameraFailure(message: 'Camera not available')),
        );
        return bloc;
      },
      act: (bloc) => bloc.add(const InitializeCameraEvent()),
      expect: () => [
        const CameraInitializing(),
        const CameraError(message: 'Camera not available'),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should emit CameraReady with isFlashSupported=false when flash not supported',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => Either.right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => Either.right(false));
        return bloc;
      },
      seed: () => const CameraInitial(),
      act: (bloc) => bloc.add(const InitializeCameraEvent()),
      expect: () => [
        const CameraInitializing(),
        const CameraReady(flashMode: FlashMode.off, isFlashSupported: false),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should toggle flash mode from off to on',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => Either.right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => Either.right(true));
        when(
          () => mockSetFlashMode(FlashMode.on),
        ).thenAnswer((_) async => Either.right(null));
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (bloc) => bloc.add(const ToggleFlashEvent()),
      expect: () => [
        const CameraReady(flashMode: FlashMode.on, isFlashSupported: true),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should toggle flash mode from on to auto',
      build: () {
        when(
          () => mockSetFlashMode(FlashMode.auto),
        ).thenAnswer((_) async => Either.right(null));
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.on, isFlashSupported: true),
      act: (bloc) => bloc.add(const ToggleFlashEvent()),
      expect: () => [
        const CameraReady(flashMode: FlashMode.auto, isFlashSupported: true),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should emit CameraError then CameraReady when flash toggle fails',
      build: () {
        when(() => mockSetFlashMode(FlashMode.on)).thenAnswer(
          (_) async =>
              Either.left(CameraFailure(message: 'Flash not available')),
        );
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (bloc) => bloc.add(const ToggleFlashEvent()),
      expect: () => [
        const CameraError(message: 'Flash not available'),
        const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should capture, save to gallery, and return to CameraReady with lastPhotoPath',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => Either.right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => Either.right(true));
        when(
          () => mockCapturePhoto(),
        ).thenAnswer((_) async => Either.right('/tmp/photo.jpg'));
        when(
          () => mockSavePhoto('/tmp/photo.jpg'),
        ).thenAnswer((_) async => Either.right('/saved/photo.jpg'));
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (bloc) => bloc.add(const CapturePhotoEvent()),
      expect: () => [
        const CameraCapturing(flashMode: FlashMode.off),
        const CameraCaptureSuccess(
          photoPath: '/saved/photo.jpg',
          flashMode: FlashMode.off,
        ),
        const CameraReady(
          flashMode: FlashMode.off,
          lastPhotoPath: '/saved/photo.jpg',
          isFlashSupported: true,
        ),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should emit [CameraCapturing, CameraError] when capture fails',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => Either.right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => Either.right(true));
        when(() => mockCapturePhoto()).thenAnswer(
          (_) async => Either.left(CameraFailure(message: 'Capture failed')),
        );
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (bloc) => bloc.add(const CapturePhotoEvent()),
      expect: () => [
        const CameraCapturing(flashMode: FlashMode.off),
        const CameraError(message: 'Capture failed'),
      ],
    );
  });
}
