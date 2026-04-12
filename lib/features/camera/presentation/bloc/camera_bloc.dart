import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/capture_photo.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/dispose_camera.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/save_photo.dart'
    as usecase;
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';

class CameraBloc extends Bloc<CameraEvent, CameraState> {
  final usecase.InitializeCamera initializeCamera;
  final usecase.CapturePhoto capturePhoto;
  final usecase.SetFlashMode setFlashMode;
  final usecase.DisposeCamera disposeCamera;
  final usecase.SavePhoto savePhoto;
  final CameraControllerProvider controllerProvider;
  final CameraRepository cameraRepository;

  CameraBloc({
    required this.initializeCamera,
    required this.capturePhoto,
    required this.setFlashMode,
    required this.disposeCamera,
    required this.savePhoto,
    required this.controllerProvider,
    required this.cameraRepository,
  }) : super(const CameraInitial()) {
    on<InitializeCameraEvent>(_onInitializeCamera);
    on<DisposeCameraEvent>(_onDisposeCamera);
    on<ToggleFlashEvent>(_onToggleFlash);
    on<SetFlashModeEvent>(_onSetFlashMode);
    on<CapturePhotoEvent>(_onCapturePhoto);
  }

  Future<void> _onInitializeCamera(
    InitializeCameraEvent event,
    Emitter<CameraState> emit,
  ) async {
    emit(const CameraInitializing());

    final result = await initializeCamera();

    // Extract failure from Either if present
    final failure = result.fold((l) => l, (r) => null);
    if (failure != null) {
      emit(
        CameraError(message: failure.message ?? 'Camera initialization failed'),
      );
      return;
    }

    // Check if flash is supported
    final flashSupportedResult = await cameraRepository.isFlashSupported();
    final isFlashSupported = flashSupportedResult.getOrElse((_) => false);

    emit(
      CameraReady(
        flashMode: FlashMode.off,
        controller: controllerProvider.controller,
        isFlashSupported: isFlashSupported,
      ),
    );
  }

  Future<void> _onDisposeCamera(
    DisposeCameraEvent event,
    Emitter<CameraState> emit,
  ) async {
    await disposeCamera();
    emit(const CameraInitial());
  }

  Future<void> _onToggleFlash(
    ToggleFlashEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    final newFlashMode = currentState.flashMode.next();
    await _setFlashModeAndEmit(newFlashMode, currentState, emit);
  }

  Future<void> _onSetFlashMode(
    SetFlashModeEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    await _setFlashModeAndEmit(event.mode, currentState, emit);
  }

  Future<void> _setFlashModeAndEmit(
    FlashMode mode,
    CameraReady currentState,
    Emitter<CameraState> emit,
  ) async {
    final result = await setFlashMode(mode);

    result.fold((failure) {
      emit(CameraError(message: failure.message ?? 'Failed to set flash mode'));
      emit(currentState);
    }, (_) => emit(currentState.copyWith(flashMode: mode)));
  }

  Future<void> _onCapturePhoto(
    CapturePhotoEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    emit(
      CameraCapturing(
        flashMode: currentState.flashMode,
        controller: currentState.controller,
      ),
    );

    final captureResult = await capturePhoto();

    await captureResult.fold(
      (failure) async => emit(
        CameraError(message: failure.message ?? 'Failed to capture photo'),
      ),
      (tempPath) async {
        final saveResult = await savePhoto(tempPath);

        await saveResult.fold(
          (failure) async => emit(
            CameraError(message: failure.message ?? 'Failed to save photo'),
          ),
          (savedPath) async {
            emit(
              CameraCaptureSuccess(
                photoPath: savedPath,
                flashMode: currentState.flashMode,
              ),
            );
            emit(
              CameraReady(
                flashMode: currentState.flashMode,
                controller: currentState.controller,
                lastPhotoPath: savedPath,
              ),
            );
          },
        );
      },
    );
  }
}
