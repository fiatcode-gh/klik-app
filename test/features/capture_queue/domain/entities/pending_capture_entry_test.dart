import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';

void main() {
  group('PendingCaptureEntry', () {
    test('stores id, rawJpegPath, and optional style', () {
      const entry = PendingCaptureEntry(
        id: 'cap-7',
        rawJpegPath: '/data/cache/CAP123.jpg',
        style: CameraStyle.s1_01,
      );
      expect(entry.id, 'cap-7');
      expect(entry.rawJpegPath, '/data/cache/CAP123.jpg');
      expect(entry.style, CameraStyle.s1_01);
    });

    test('null style is allowed (raw passthrough case)', () {
      const entry = PendingCaptureEntry(
        id: 'cap-8',
        rawJpegPath: '/data/cache/CAP124.jpg',
        style: null,
      );
      expect(entry.style, isNull);
    });

    test('copyWith preserves id and rawJpegPath, replaces style', () {
      const entry = PendingCaptureEntry(
        id: 'cap-7',
        rawJpegPath: '/data/cache/CAP123.jpg',
        style: CameraStyle.s1_01,
      );
      final updated = entry.copyWith(style: CameraStyle.s2_01);
      expect(updated.id, 'cap-7');
      expect(updated.rawJpegPath, '/data/cache/CAP123.jpg');
      expect(updated.style, CameraStyle.s2_01);
    });

    test('value equality', () {
      const a = PendingCaptureEntry(
        id: 'cap-7',
        rawJpegPath: '/data/cache/CAP123.jpg',
        style: CameraStyle.s1_01,
      );
      const b = PendingCaptureEntry(
        id: 'cap-7',
        rawJpegPath: '/data/cache/CAP123.jpg',
        style: CameraStyle.s1_01,
      );
      const c = PendingCaptureEntry(
        id: 'cap-8',
        rawJpegPath: '/data/cache/CAP123.jpg',
        style: CameraStyle.s1_01,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });
}
