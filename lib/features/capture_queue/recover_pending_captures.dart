import 'dart:developer' as developer;

import 'package:klik/core/di/injection_container.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';

Future<void> recoverPendingCaptures() async {
  final store = sl<PendingCapturesStore>();
  final queue = sl<CaptureQueue>();
  final entries = await store.read();
  developer.log(
    'recoverPendingCaptures: read ${entries.length} entries from manifest',
    name: 'klik.recovery',
  );
  for (final entry in entries) {
    final id = queue.enqueue(
      rawJpegPath: entry.rawJpegPath,
      style: entry.style,
    );
    developer.log(
      'recoverPendingCaptures: enqueued $id for raw=${entry.rawJpegPath} style=${entry.style?.name ?? "null"}',
      name: 'klik.recovery',
    );
  }
}
