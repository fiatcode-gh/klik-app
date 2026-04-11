import 'package:bloc_test/bloc_test.dart';
import 'package:camera/camera.dart' hide FlashMode;
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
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

void main() {
  late CameraBloc bloc;
  late MockInitializeCamera mockInitializeCamera;
  late MockCapturePhoto mockCapturePhoto;
  late MockSetFlashMode mockSetFlashMode;
  late MockDisposeCamera mockDisposeCamera;
  late MockSavePhoto mockSavePhoto;
  late MockCameraControllerProvider mockControllerProvider;

  setUp(() {
    mockInitializeCamera = MockInitializeCamera();
    mockCapturePhoto = MockCapturePhoto();
    mockSetFlashMode = MockSetFlashMode();
    mockDisposeCamera = MockDisposeCamera();
    mockSavePhoto = MockSavePhoto();
    mockControllerProvider = MockCameraControllerProvider();
    when(() => mockControllerProvider.controller).thenReturn(null);
    bloc = CameraBloc(
      initializeCamera: mockInitializeCamera,
      capturePhoto: mockCapturePhoto,
      setFlashMode: mockSetFlashMode,
      disposeCamera: mockDisposeCamera,
      savePhoto: mockSavePhoto,
      controllerProvider: mockControllerProvider,
    );
  });

  tearDown(() {
    bloc.close();
  });

  group('CameraBloc', () {
    blocTest<CameraBloc, CameraState>(
      'should emit [CameraInitializing, CameraReady] when initialization succeeds',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => const Right(null));
        return bloc;
      },
      act: (bloc) => bloc.add(const InitializeCameraEvent()),
      expect: () => [
        const CameraInitializing(),
        const CameraReady(flashMode: FlashMode.off),
      ],
      verify: (_) {
        verify(() => mockInitializeCamera()).called(1);
      },
    );

    blocTest<CameraBloc, CameraState>(
      'should emit [CameraInitializing, CameraError] when initialization fails',
      build: () {
        when(() => mockInitializeCamera()).thenAnswer(
          (_) async =>
              const Left(CameraFailure(message: 'Camera not available')),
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
      'should toggle flash mode from off to on',
      build: () {
        when(
          () => mockInitializeCamera(),
        ).thenAnswer((_) async => const Right(null));
        when(
          () => mockSetFlashMode(FlashMode.on),
        ).thenAnswer((_) async => const Right(null));
        return bloc;
      },
      seed: () => const CameraReady(flashMode: FlashMode.off),
      act: (bloc) => bloc.add(const ToggleFlashEvent()),
      expect: () => [const CameraReady(flashMode: FlashMode.on)],
    );

    blocTest<CameraBloc, CameraState>(
      'should toggle flash mode from on to auto',
      build: () {
        when(
          () => mockSetFlashMode(FlashMode.auto),
        ).thenAnswer((_) async => const Right(null));
        return bloc;
      },
      seed: () => const CameraReady(flashMode: FlashMode.on),
      act: (bloc) => bloc.add(const ToggleFlashEvent()),
      expect: () => [const CameraReady(flashMode: FlashMode.auto)],
    );

    blocTest<CameraBloc, CameraState>(
      'should emit CameraError then CameraReady when flash toggle fails',
      build: () {
        when(() => mockSetFlashMode(FlashMode.on)).thenAnswer(
          (_) async =>
              const Left(CameraFailure(message: 'Flash not available')),
        );
        return bloc;
      },
      seed: () => const CameraReady(flashMode: FlashMode.off),
      act: (bloc) => bloc.add(const ToggleFlashEvent()),
      expect: () => [
        const CameraError(message: 'Flash not available'),
        const CameraReady(flashMode: FlashMode.off),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should capture, save to gallery, and return to CameraReady with lastPhotoPath',
      build: () {
        when(
          () => mockCapturePhoto(),
        ).thenAnswer((_) async => const Right('/tmp/photo.jpg'));
        when(
          () => mockSavePhoto('/tmp/photo.jpg'),
        ).thenAnswer((_) async => const Right('/saved/photo.jpg'));
        return bloc;
      },
      seed: () => const CameraReady(flashMode: FlashMode.off),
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
        ),
      ],
    );

    blocTest<CameraBloc, CameraState>(
      'should emit [CameraCapturing, CameraError] when capture fails',
      build: () {
        when(() => mockCapturePhoto()).thenAnswer(
          (_) async => const Left(CameraFailure(message: 'Capture failed')),
        );
        return bloc;
      },
      seed: () => const CameraReady(flashMode: FlashMode.off),
      act: (bloc) => bloc.add(const CapturePhotoEvent()),
      expect: () => [
        const CameraCapturing(flashMode: FlashMode.off),
        const CameraError(message: 'Capture failed'),
      ],
    );
  });
}
