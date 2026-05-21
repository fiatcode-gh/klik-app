import 'package:bloc_test/bloc_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/core/widgets/top_status_text.dart';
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
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
import 'package:mocktail/mocktail.dart';

class MockInitializeCamera extends Mock implements usecase.InitializeCamera {}

class MockCapturePhoto extends Mock implements usecase.CapturePhoto {}

class MockSetFlashMode extends Mock implements usecase.SetFlashMode {}

class MockDisposeCamera extends Mock implements usecase.DisposeCamera {}

class MockCameraControllerProvider extends Mock
    implements CameraControllerProvider {}

class MockCameraRepository extends Mock implements CameraRepository {}

class MockCaptureQueue extends Mock implements CaptureQueue {}

class MockTopStatusController extends Mock implements TopStatusController {}

void main() {
  setUpAll(() {
    registerFallbackValue(CameraStyle.s1_01);
  });
  late CameraBloc bloc;
  late MockInitializeCamera mockInitializeCamera;
  late MockCapturePhoto mockCapturePhoto;
  late MockSetFlashMode mockSetFlashMode;
  late MockDisposeCamera mockDisposeCamera;
  late MockCameraControllerProvider mockControllerProvider;
  late MockCameraRepository mockCameraRepository;
  late MockCaptureQueue mockCaptureQueue;
  late MockTopStatusController mockTopStatusController;

  setUp(() {
    mockInitializeCamera = MockInitializeCamera();
    mockCapturePhoto = MockCapturePhoto();
    mockSetFlashMode = MockSetFlashMode();
    mockDisposeCamera = MockDisposeCamera();
    mockControllerProvider = MockCameraControllerProvider();
    mockCameraRepository = MockCameraRepository();
    mockCaptureQueue = MockCaptureQueue();
    mockTopStatusController = MockTopStatusController();
    when(() => mockControllerProvider.controller).thenReturn(null);
    bloc = CameraBloc(
      initializeCamera: mockInitializeCamera,
      capturePhoto: mockCapturePhoto,
      setFlashMode: mockSetFlashMode,
      disposeCamera: mockDisposeCamera,
      controllerProvider: mockControllerProvider,
      cameraRepository: mockCameraRepository,
      captureQueue: mockCaptureQueue,
      topStatusController: mockTopStatusController,
    );
  });

  tearDown(() {
    bloc.close();
  });

  group('CameraBloc', () {
    blocTest<CameraBloc, CameraState>(
      'should emit [CameraInitializing, CameraReady] with flash support when initialization succeeds',
      build: () {
        when(() => mockInitializeCamera()).thenAnswer((_) async => right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => right(true));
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
          (_) async => left(CameraFailure(message: 'Camera not available')),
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
        when(() => mockInitializeCamera()).thenAnswer((_) async => right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => right(false));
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
        when(() => mockInitializeCamera()).thenAnswer((_) async => right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => right(true));
        when(
          () => mockSetFlashMode(FlashMode.on),
        ).thenAnswer((_) async => right(null));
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
        ).thenAnswer((_) async => right(null));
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
          (_) async => left(CameraFailure(message: 'Flash not available')),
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
      'should emit [CameraCapturing, CameraError] when capture fails',
      build: () {
        when(() => mockInitializeCamera()).thenAnswer((_) async => right(null));
        when(
          () => mockCameraRepository.isFlashSupported(),
        ).thenAnswer((_) async => right(true));
        when(() => mockCapturePhoto()).thenAnswer(
          (_) async => left(CameraFailure(message: 'Capture failed')),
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

    blocTest<CameraBloc, CameraState>(
      'enqueues raw capture into CaptureQueue and returns to CameraReady',
      build: () {
        when(
          () => mockCapturePhoto(),
        ).thenAnswer((_) async => right('/tmp/raw.jpg'));
        when(
          () => mockCaptureQueue.enqueue(
            rawJpegPath: any(named: 'rawJpegPath'),
            style: any(named: 'style'),
          ),
        ).thenReturn('cap-0');
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (b) => b.add(const CapturePhotoEvent(style: CameraStyle.s1_01)),
      expect: () => [isA<CameraCapturing>(), isA<CameraReady>()],
      verify: (_) {
        verify(
          () => mockCaptureQueue.enqueue(
            rawJpegPath: '/tmp/raw.jpg',
            style: CameraStyle.s1_01,
          ),
        ).called(1);
        verifyNever(() => mockTopStatusController.show(any()));
      },
    );

    blocTest<CameraBloc, CameraState>(
      'enqueues with null style when no filter selected',
      build: () {
        when(
          () => mockCapturePhoto(),
        ).thenAnswer((_) async => right('/tmp/raw.jpg'));
        when(
          () => mockCaptureQueue.enqueue(
            rawJpegPath: any(named: 'rawJpegPath'),
            style: any(named: 'style'),
          ),
        ).thenReturn('cap-1');
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (b) => b.add(const CapturePhotoEvent()),
      expect: () => [isA<CameraCapturing>(), isA<CameraReady>()],
      verify: (_) {
        verify(
          () => mockCaptureQueue.enqueue(
            rawJpegPath: '/tmp/raw.jpg',
            style: null,
          ),
        ).called(1);
      },
    );

    blocTest<CameraBloc, CameraState>(
      'shows top status when queue is full (enqueue returns null)',
      build: () {
        when(
          () => mockCapturePhoto(),
        ).thenAnswer((_) async => right('/tmp/raw.jpg'));
        when(
          () => mockCaptureQueue.enqueue(
            rawJpegPath: any(named: 'rawJpegPath'),
            style: any(named: 'style'),
          ),
        ).thenReturn(null);
        return bloc;
      },
      seed: () =>
          const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
      act: (b) => b.add(const CapturePhotoEvent()),
      expect: () => [isA<CameraCapturing>(), isA<CameraReady>()],
      verify: (_) {
        verify(() => mockTopStatusController.show('Queue full')).called(1);
      },
    );
  });
}
