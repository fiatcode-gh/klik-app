import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:klik/features/camera_settings/presentation/widgets/format_toggle.dart';
import 'package:klik/features/camera_settings/presentation/widgets/style_scroller.dart';

/// A compact dropdown menu shown anchored to the top-right settings button.
///
/// Place this widget in a Stack with [Positioned] coordinates; tapping outside
/// the dropdown card invokes [onDismiss]. The widget itself manages the
/// scrim + tap-outside gesture for you.
class SettingsMenuDropdown extends StatelessWidget {
  final CameraSettingsState state;
  final ValueChanged<CaptureFormat> onFormatChanged;
  final ValueChanged<CameraStyle?> onStyleChanged;
  final VoidCallback onDismiss;

  /// Distance from the right edge of the screen to the dropdown's right edge.
  final double rightInset;

  /// Distance from the top of the screen to the dropdown's top edge.
  /// Typically: status bar height + settings button height + a small gap.
  final double topInset;

  const SettingsMenuDropdown({
    super.key,
    required this.state,
    required this.onFormatChanged,
    required this.onStyleChanged,
    required this.onDismiss,
    required this.rightInset,
    required this.topInset,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dropdownWidth = (screenWidth * 0.8).clamp(240.0, 320.0);

    return Stack(
      children: [
        // Transparent scrim that captures outside taps.
        Positioned.fill(
          child: GestureDetector(
            onTap: onDismiss,
            behavior: HitTestBehavior.opaque,
            child: const SizedBox.expand(),
          ),
        ),
        // The dropdown card itself.
        Positioned(
          top: topInset,
          right: rightInset,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: dropdownWidth,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Format',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FormatToggle(
                    value: state.format,
                    onChanged: onFormatChanged,
                    disabledFormats: const {CaptureFormat.raw},
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Style',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  StyleScroller(
                    selected: state.style,
                    enabled: state.styleIsAvailable,
                    onSelected: onStyleChanged,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
