import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

enum QueuedCaptureState { pending, styling, completed, failed }

class QueuedCapture extends Equatable {
  final String id;
  final String rawJpegPath;
  final CameraStyle? style;
  final QueuedCaptureState state;
  final String? styledJpegPath;
  final String? savedFilePath;

  const QueuedCapture({
    required this.id,
    required this.rawJpegPath,
    required this.style,
    this.state = QueuedCaptureState.pending,
    this.styledJpegPath,
    this.savedFilePath,
  });

  QueuedCapture copyWith({
    QueuedCaptureState? state,
    String? styledJpegPath,
    String? savedFilePath,
  }) {
    return QueuedCapture(
      id: id,
      rawJpegPath: rawJpegPath,
      style: style,
      state: state ?? this.state,
      styledJpegPath: styledJpegPath ?? this.styledJpegPath,
      savedFilePath: savedFilePath ?? this.savedFilePath,
    );
  }

  @override
  List<Object?> get props => [
    id,
    rawJpegPath,
    style,
    state,
    styledJpegPath,
    savedFilePath,
  ];
}
