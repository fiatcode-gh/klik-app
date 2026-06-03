import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
import 'package:klik/features/capture_queue/recover_pending_captures.dart';
import 'package:mocktail/mocktail.dart';

class _MockPendingCapturesStore extends Mock implements PendingCapturesStore {}

class _MockCaptureQueue extends Mock implements CaptureQueue {}

void main() {
  late _MockPendingCapturesStore store;
  late _MockCaptureQueue queue;

  setUp(() {
    final sl = GetIt.instance;
    if (sl.isRegistered<PendingCapturesStore>()) {
      sl.unregister<PendingCapturesStore>();
    }
    if (sl.isRegistered<CaptureQueue>()) {
      sl.unregister<CaptureQueue>();
    }
    store = _MockPendingCapturesStore();
    queue = _MockCaptureQueue();
    sl.registerSingleton<PendingCapturesStore>(store);
    sl.registerSingleton<CaptureQueue>(queue);
    when(
      () => queue.enqueue(
        rawJpegPath: any(named: 'rawJpegPath'),
        style: any(named: 'style'),
      ),
    ).thenReturn('cap-x');
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  test('re-enqueues every entry from the manifest', () async {
    when(() => store.read()).thenAnswer(
      (_) async => [
        const PendingCaptureEntry(
          id: 'a',
          rawJpegPath: '/p/CAP1.jpg',
          style: CameraStyle.s1_01,
        ),
        const PendingCaptureEntry(
          id: 'b',
          rawJpegPath: '/p/CAP2.jpg',
          style: null,
        ),
        const PendingCaptureEntry(
          id: 'c',
          rawJpegPath: '/p/CAP3.jpg',
          style: CameraStyle.s2_01,
        ),
      ],
    );

    await recoverPendingCaptures();

    verify(
      () => queue.enqueue(rawJpegPath: '/p/CAP1.jpg', style: CameraStyle.s1_01),
    ).called(1);
    verify(
      () => queue.enqueue(rawJpegPath: '/p/CAP2.jpg', style: null),
    ).called(1);
    verify(
      () => queue.enqueue(rawJpegPath: '/p/CAP3.jpg', style: CameraStyle.s2_01),
    ).called(1);
  });

  test('empty manifest results in zero enqueues', () async {
    when(() => store.read()).thenAnswer((_) async => []);

    await recoverPendingCaptures();

    verifyNever(
      () => queue.enqueue(
        rawJpegPath: any(named: 'rawJpegPath'),
        style: any(named: 'style'),
      ),
    );
  });
}
