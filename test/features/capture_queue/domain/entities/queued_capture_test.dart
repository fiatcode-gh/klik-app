import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';

void main() {
  group('QueuedCapture', () {
    test('initial pending state', () {
      final cap = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.s1_01,
      );
      expect(cap.state, QueuedCaptureState.pending);
      expect(cap.styledJpegPath, isNull);
      expect(cap.savedFilePath, isNull);
    });

    test('copyWith transitions state and adds styled path', () {
      final cap = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.s1_01,
      );
      final styling = cap.copyWith(state: QueuedCaptureState.styling);
      final done = styling.copyWith(
        state: QueuedCaptureState.completed,
        styledJpegPath: '/tmp/styled.jpg',
        savedFilePath: '/dcim/Klik/img1.jpg',
      );
      expect(styling.state, QueuedCaptureState.styling);
      expect(done.state, QueuedCaptureState.completed);
      expect(done.styledJpegPath, '/tmp/styled.jpg');
      expect(done.savedFilePath, '/dcim/Klik/img1.jpg');
      expect(done.rawJpegPath, '/tmp/raw.jpg');
    });

    test('equality is value-based', () {
      final a = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.s1_01,
      );
      final b = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.s1_01,
      );
      expect(a, equals(b));
    });

    test('null style is allowed (no-filter capture)', () {
      final cap = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: null,
      );
      expect(cap.style, isNull);
    });
  });
}
