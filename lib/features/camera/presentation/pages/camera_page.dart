import 'package:camera/camera.dart' hide FlashMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/camera/data/datasources/camera_local_data_source.dart';
import 'package:klik/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/usecases/capture_photo.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart'
    as usecase;
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';
import 'package:klik/features/camera/presentation/widgets/camera_preview_widget.dart';
import 'package:klik/features/camera/presentation/widgets/capture_button.dart';
import 'package:klik/features/camera/presentation/widgets/flash_toggle_button.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  late CameraBloc _cameraBloc;

  @override
  void initState() {
    super.initState();
    final cameraDataSource = CameraLocalDataSource();
    final cameraRepository = CameraRepositoryImpl(
      localDataSource: cameraDataSource,
    );
    _cameraBloc = CameraBloc(
      initializeCamera: usecase.InitializeCamera(cameraRepository),
      capturePhoto: usecase.CapturePhoto(cameraRepository),
      setFlashMode: usecase.SetFlashMode(cameraRepository),
    );
    _cameraBloc.add(const InitializeCameraEvent());
  }

  @override
  void dispose() {
    _cameraBloc.add(const DisposeCameraEvent());
    _cameraBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cameraBloc,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: BlocConsumer<CameraBloc, CameraState>(
          listener: (context, state) {
            if (state is CameraCaptureSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Photo captured!'),
                  duration: Duration(seconds: 1),
                ),
              );
            } else if (state is CameraError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is CameraInitializing) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is CameraError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.message,
                      style: Theme.of(context).textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        _cameraBloc.add(const InitializeCameraEvent());
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            if (state is CameraReady || state is CameraCapturing) {
              final cameraDataSource = CameraLocalDataSource();
              final controller = cameraDataSource.controller;
              final flashMode = state is CameraReady
                  ? state.flashMode
                  : (state as CameraCapturing).flashMode;
              final isCapturing = state is CameraCapturing;

              if (controller == null || !controller.value.isInitialized) {
                return const Center(child: CircularProgressIndicator());
              }

              return _buildCameraView(
                context,
                controller,
                flashMode,
                isCapturing,
              );
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  Widget _buildCameraView(
    BuildContext context,
    CameraController controller,
    FlashMode flashMode,
    bool isCapturing,
  ) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(child: CameraPreviewWidget(controller: controller)),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FlashToggleButton(
                  flashMode: flashMode,
                  onTap: isCapturing
                      ? () {}
                      : () => _cameraBloc.add(const ToggleFlashEvent()),
                ),
                const SizedBox(width: 32),
                CaptureButton(
                  onTap: () => _cameraBloc.add(const CapturePhotoEvent()),
                  isCapturing: isCapturing,
                ),
                const SizedBox(width: 56),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
