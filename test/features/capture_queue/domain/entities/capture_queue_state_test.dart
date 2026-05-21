import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/capture_queue_state.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';

void main() {
  group('CaptureQueueState', () {
    test('empty state has no captures and no latest', () {
      const s = CaptureQueueState.empty();
      expect(s.captures, isEmpty);
      expect(s.latest, isNull);
    });

    test('latest is the most-recently-enqueued capture', () {
      final a = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/a.jpg',
        style: CameraStyle.s1_01,
      );
      final b = QueuedCapture(
        id: 'b',
        rawJpegPath: '/tmp/b.jpg',
        style: CameraStyle.s2_01,
      );
      final s = CaptureQueueState(captures: [a, b]);
      expect(s.latest, equals(b));
    });

    test('equality is value-based', () {
      final a = QueuedCapture(id: 'a', rawJpegPath: '/tmp/a.jpg', style: null);
      final s1 = CaptureQueueState(captures: [a]);
      final s2 = CaptureQueueState(captures: [a]);
      expect(s1, equals(s2));
    });

    test(
      'equality holds for structurally equal captures in separate instances',
      () {
        final c1 = QueuedCapture(
          id: 'x',
          rawJpegPath: '/tmp/x.jpg',
          style: null,
        );
        final c2 = QueuedCapture(
          id: 'x',
          rawJpegPath: '/tmp/x.jpg',
          style: null,
        );
        expect(identical(c1, c2), isFalse);
        expect(c1, equals(c2));
        final s1 = CaptureQueueState(captures: [c1]);
        final s2 = CaptureQueueState(captures: [c2]);
        expect(s1, equals(s2));
      },
    );
  });
}
