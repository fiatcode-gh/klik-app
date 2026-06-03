import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class PendingCaptureEntry extends Equatable {
  final String id;
  final String rawJpegPath;
  final CameraStyle? style;

  const PendingCaptureEntry({
    required this.id,
    required this.rawJpegPath,
    required this.style,
  });

  PendingCaptureEntry copyWith({
    String? id,
    String? rawJpegPath,
    CameraStyle? style,
  }) {
    return PendingCaptureEntry(
      id: id ?? this.id,
      rawJpegPath: rawJpegPath ?? this.rawJpegPath,
      style: style ?? this.style,
    );
  }

  @override
  List<Object?> get props => [id, rawJpegPath, style];
}
