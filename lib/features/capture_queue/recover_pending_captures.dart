import 'package:klik/core/di/injection_container.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';

Future<void> recoverPendingCaptures() async {
  final store = sl<PendingCapturesStore>();
  final queue = sl<CaptureQueue>();
  final entries = await store.read();
  for (final entry in entries) {
    queue.enqueue(rawJpegPath: entry.rawJpegPath, style: entry.style);
  }
}
