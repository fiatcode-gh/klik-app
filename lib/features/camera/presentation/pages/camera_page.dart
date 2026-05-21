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
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_bloc.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_event.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:klik/features/camera_settings/presentation/widgets/film_emulation_preview.dart';
import 'package:klik/features/camera_settings/presentation/widgets/settings_menu_button.dart';
import 'package:klik/features/camera_settings/presentation/widgets/settings_menu_dropdown.dart';
import 'package:klik/core/widgets/top_status_text.dart';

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

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _cameraBloc),
        BlocProvider<CameraSettingsBloc>(
          create: (_) =>
              sl<CameraSettingsBloc>()..add(const LoadSettingsEvent()),
        ),
      ],
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: BlocConsumer<CameraBloc, CameraState>(
          listener: (context, state) {
            if (state is CameraError) {
              sl<TopStatusController>().show(state.message);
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
    bool isFlashSupported,
  ) {
    final cameraPreview = AnimatedBuilder(
      animation: _flashAnimation,
      builder: (context, _) {
        return CameraPreviewWidget(
          controller: controller,
          showFlash: _showFlash,
          flashOpacity: _showFlash ? _flashAnimation.value : 0.0,
        );
      },
    );

    return Stack(
      children: [
        // Main camera layout: preview + controls
        Column(
          children: [
            // Camera preview - ABOVE controls, takes remaining space
            Expanded(
              child: Center(
                child: BlocBuilder<CameraSettingsBloc, CameraSettingsState>(
                  buildWhen: (prev, next) =>
                      prev.format != next.format || prev.style != next.style,
                  builder: (context, settings) {
                    final styleToApply =
                        settings.format.supportsStyleApplication
                        ? settings.style
                        : null;
                    return FilmEmulationPreview(
                      style: styleToApply,
                      child: cameraPreview,
                    );
                  },
                ),
              ),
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
                  BlocBuilder<CameraSettingsBloc, CameraSettingsState>(
                    builder: (context, settings) {
                      return CaptureButton(
                        onTap: () {
                          HapticFeedback.heavyImpact();
                          _triggerFlash();
                          final styleToUse =
                              settings.format.supportsStyleApplication
                              ? settings.style
                              : null;
                          _cameraBloc.add(CapturePhotoEvent(style: styleToUse));
                        },
                        isCapturing: isCapturing,
                      );
                    },
                  ),
                  GalleryThumbnailButton(captureQueue: sl<CaptureQueue>()),
                ],
              ),
            ),
          ],
        ),
        // Settings menu button — top-right overlay
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          right: 8,
          child: SettingsMenuButton(
            onTap: () =>
                context.read<CameraSettingsBloc>().add(const ToggleMenuEvent()),
          ),
        ),
        // Settings menu dropdown — anchored to top-right button when open
        BlocBuilder<CameraSettingsBloc, CameraSettingsState>(
          buildWhen: (prev, next) =>
              prev.isMenuOpen != next.isMenuOpen ||
              prev.format != next.format ||
              prev.style != next.style,
          builder: (context, settings) {
            if (!settings.isMenuOpen) return const SizedBox.shrink();
            return Positioned.fill(
              child: SettingsMenuDropdown(
                state: settings,
                topInset: MediaQuery.of(context).padding.top + 56,
                rightInset: 8,
                onFormatChanged: (f) => context.read<CameraSettingsBloc>().add(
                  SelectFormatEvent(f),
                ),
                onStyleChanged: (s) =>
                    context.read<CameraSettingsBloc>().add(SelectStyleEvent(s)),
                onDismiss: () => context.read<CameraSettingsBloc>().add(
                  const CloseMenuEvent(),
                ),
              ),
            );
          },
        ),
        // Top status text — disappearing message anchored at top, just below the settings button row
        Positioned(
          top: MediaQuery.of(context).padding.top + 64,
          left: 0,
          right: 0,
          child: Center(
            child: TopStatusText(controller: sl<TopStatusController>()),
          ),
        ),
      ],
    );
  }
}
