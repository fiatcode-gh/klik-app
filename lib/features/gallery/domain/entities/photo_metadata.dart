import 'package:equatable/equatable.dart';

class PhotoMetadata extends Equatable {
  final String fileName;
  final DateTime dateTime;
  final int fileSizeBytes;
  final int width;
  final int height;
  final int orientation;

  const PhotoMetadata({
    required this.fileName,
    required this.dateTime,
    required this.fileSizeBytes,
    required this.width,
    required this.height,
    required this.orientation,
  });

  String get fileSizeFormatted {
    if (fileSizeBytes < 1024) {
      return '$fileSizeBytes B';
    } else if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
  }

  String get resolutionFormatted => '${width}x$height';

  String get orientationLabel {
    switch (orientation) {
      case 1:
        return 'Normal';
      case 3:
        return 'Rotated 180°';
      case 6:
        return 'Rotated 90° CW';
      case 8:
        return 'Rotated 270° CW';
      default:
        return 'Unknown';
    }
  }

  @override
  List<Object?> get props => [
    fileName,
    dateTime,
    fileSizeBytes,
    width,
    height,
    orientation,
  ];
}
