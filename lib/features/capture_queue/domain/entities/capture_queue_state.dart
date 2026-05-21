import 'package:equatable/equatable.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';

class CaptureQueueState extends Equatable {
  final List<QueuedCapture> captures;

  const CaptureQueueState({required this.captures});

  const CaptureQueueState.empty() : captures = const [];

  QueuedCapture? get latest => captures.isEmpty ? null : captures.last;

  @override
  List<Object?> get props => [captures];
}
