import 'package:camera/camera.dart' hide FlashMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _CameraPageState extends State<CameraPage>
    with SingleTickerProviderStateMixin {
  late final CameraBloc _cameraBloc;
  bool _showFlash = false;
  late AnimationController _flashController;
  late Animation<double> _flashAnimation;

  _CameraPageState({required CameraBloc cameraBloc}) : _cameraBloc = cameraBloc;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _flashAnimation = Tween<double>(
      begin: 0.8,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _flashController, curve: Curves.easeOut));
    _flashController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() => _showFlash = false);
      }
    });
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  void _triggerFlash() {
    setState(() => _showFlash = true);
    _flashController.forward(from: 0);
  }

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
              _triggerFlash();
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
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.error.withValues(alpha: 0.1),
                      ),
                      child: const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: AppColors.error,
                      ),
                    ),
                    const SizedBox(height: 24),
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
                  : true;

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
    return Stack(
      children: [
        // Main content: column with viewfinder and controls
        Column(
          children: [
            // Camera preview - ABOVE controls, takes remaining space
            Expanded(
              child: Center(child: CameraPreviewWidget(controller: controller)),
            ),
            // Controls at bottom
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.black.withValues(alpha: 0.8),
                  ],
                ),
              ),
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 16,
                bottom: MediaQuery.of(context).padding.bottom + 16,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  FlashToggleButton(
                    flashMode: flashMode,
                    isSupported: isFlashSupported,
                    onTap: isCapturing
                        ? () {}
                        : () {
                            HapticFeedback.selectionClick();
                            _cameraBloc.add(const ToggleFlashEvent());
                          },
                  ),
                  CaptureButton(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _cameraBloc.add(const CapturePhotoEvent());
                    },
                    isCapturing: isCapturing,
                  ),
                  GalleryThumbnailButton(
                    lastPhotoPath: lastPhotoPath,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _openGallery();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        // Flash overlay - positioned over entire screen
        if (_showFlash)
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _flashAnimation,
                child: Container(color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}
