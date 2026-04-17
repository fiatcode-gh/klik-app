import 'package:camera/camera.dart' hide FlashMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';
import 'package:klik/features/camera/presentation/widgets/camera_preview_widget.dart';
import 'package:klik/features/camera/presentation/widgets/capture_button.dart';
import 'package:klik/features/camera/presentation/widgets/flash_toggle_button.dart';
import 'package:klik/features/camera/presentation/widgets/gallery_thumbnail_button.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/pages/gallery_page.dart';

class CameraPage extends StatefulWidget {
  final CameraBloc cameraBloc;

  const CameraPage({super.key, required this.cameraBloc});

  @override
  State<CameraPage> createState() => _CameraPageState(cameraBloc: cameraBloc);
}

class _CameraPageState extends State<CameraPage> {
  late final CameraBloc _cameraBloc;

  _CameraPageState({required CameraBloc cameraBloc}) : _cameraBloc = cameraBloc;

  void _openGallery() {
    final galleryBloc = sl<GalleryBloc>();
    galleryBloc.add(const RefreshPhotos());
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: galleryBloc,
          child: GalleryPage(galleryBloc: galleryBloc),
        ),
      ),
    );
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: _openGallery,
                          child: const Text('Go to Gallery'),
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton(
                          onPressed: () {
                            _cameraBloc.add(const InitializeCameraEvent());
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }

            if (state is CameraReady || state is CameraCapturing) {
              final controller = state is CameraReady
                  ? state.controller
                  : (state as CameraCapturing).controller;
              final flashMode = state is CameraReady
                  ? state.flashMode
                  : (state as CameraCapturing).flashMode;
              final isCapturing = state is CameraCapturing;
              final lastPhotoPath = state is CameraReady
                  ? state.lastPhotoPath
                  : null;
              final isFlashSupported = state is CameraReady
                  ? state.isFlashSupported
                  : true; // Capturing state inherits from Ready, but safe default

              if (controller == null || !controller.value.isInitialized) {
                return const Center(child: CircularProgressIndicator());
              }

              return _buildCameraView(
                context,
                controller,
                flashMode,
                isCapturing,
                lastPhotoPath,
                isFlashSupported,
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
    String? lastPhotoPath,
    bool isFlashSupported,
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
                  isSupported: isFlashSupported,
                  onTap: isCapturing
                      ? () {}
                      : () => _cameraBloc.add(const ToggleFlashEvent()),
                ),
                CaptureButton(
                  onTap: () => _cameraBloc.add(const CapturePhotoEvent()),
                  isCapturing: isCapturing,
                ),
                GalleryThumbnailButton(
                  lastPhotoPath: lastPhotoPath,
                  onTap: _openGallery,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
