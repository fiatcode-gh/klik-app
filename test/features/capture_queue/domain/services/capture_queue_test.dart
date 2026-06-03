import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/core/widgets/top_status_text.dart';
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:mocktail/mocktail.dart';

class _MockApplyStyleToJpeg extends Mock implements ApplyStyleToJpeg {}

class _MockSavePhoto extends Mock implements SavePhoto {}

class _MockTopStatusController extends Mock implements TopStatusController {}

class _MockPendingCapturesStore extends Mock implements PendingCapturesStore {}

void main() {
  late _MockApplyStyleToJpeg applyStyle;
  late _MockSavePhoto savePhoto;
  late _MockTopStatusController topStatusController;
  late _MockPendingCapturesStore pendingCapturesStore;
  late List<List<PendingCaptureEntry>> writeCalls;
  late CaptureQueue queue;

  setUp(() {
    applyStyle = _MockApplyStyleToJpeg();
    savePhoto = _MockSavePhoto();
    topStatusController = _MockTopStatusController();
    pendingCapturesStore = _MockPendingCapturesStore();
    writeCalls = <List<PendingCaptureEntry>>[];
    when(() => pendingCapturesStore.write(any())).thenAnswer((inv) async {
      final args = inv.positionalArguments;
      if (args.isNotEmpty && args.first is List<PendingCaptureEntry>) {
        writeCalls.add(
          List<PendingCaptureEntry>.from(
            args.first as List<PendingCaptureEntry>,
          ),
        );
      }
    });
    queue = CaptureQueue(
      applyStyleToJpeg: applyStyle,
      savePhoto: savePhoto,
      topStatusController: topStatusController,
      pendingCapturesStore: pendingCapturesStore,
    );
  });

  setUpAll(() {
    registerFallbackValue(CameraStyle.s1_01);
  });

  Future<void> pumpUntil(bool Function() condition) async {
    final stop = DateTime.now().add(const Duration(seconds: 2));
    while (DateTime.now().isBefore(stop)) {
      if (condition()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw StateError('condition not satisfied within timeout');
  }

  test('enqueue adds a pending capture and returns its id', () {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => right('/tmp/styled.jpg'));
    when(
      () => savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

    final id = queue.enqueue(
      rawJpegPath: '/tmp/raw.jpg',
      style: CameraStyle.s1_01,
    );

    expect(id, isNotNull);
    expect(id, isNotEmpty);
    expect(queue.listenable.value.latest, isNotNull);
    expect(queue.listenable.value.latest!.id, id);
    expect(
      queue.listenable.value.latest!.state,
      anyOf(QueuedCaptureState.pending, QueuedCaptureState.styling),
    );
  });

  test(
    'successful processing transitions to completed with paths populated',
    () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/styled.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: CameraStyle.s1_01);

      await pumpUntil(
        () =>
            queue.listenable.value.latest?.state ==
            QueuedCaptureState.completed,
      );

      final entry = queue.listenable.value.latest!;
      expect(entry.state, QueuedCaptureState.completed);
      expect(entry.styledJpegPath, '/tmp/styled.jpg');
      expect(entry.savedFilePath, '/dcim/Klik/img1.jpg');
      verifyNever(() => topStatusController.show(any()));
    },
  );

  test(
    'worker is serial: second capture stays pending until first completes',
    () async {
      final firstStyleCompleter = Completer<Either<Failure, String>>();
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((inv) {
        final path = inv.namedArguments[#jpegPath] as String;
        if (path == '/tmp/raw1.jpg') return firstStyleCompleter.future;
        return Future.value(right('/tmp/styled-2.jpg'));
      });
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/raw1.jpg', style: CameraStyle.s1_01);
      queue.enqueue(rawJpegPath: '/tmp/raw2.jpg', style: CameraStyle.s2_01);

      await Future<void>.delayed(const Duration(milliseconds: 50));

      final state = queue.listenable.value;
      expect(state.captures.length, 2);
      expect(state.captures[0].state, QueuedCaptureState.styling);
      expect(state.captures[1].state, QueuedCaptureState.pending);

      firstStyleCompleter.complete(right('/tmp/styled-1.jpg'));
      await pumpUntil(
        () => queue.listenable.value.captures.every(
          (c) => c.state == QueuedCaptureState.completed,
        ),
      );
      verifyNever(() => topStatusController.show(any()));
    },
  );

  test('style failure marks capture as failed and continues', () async {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => left(CameraFailure(message: 'shader bork')));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: CameraStyle.s1_01);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.failed,
    );

    final entry = queue.listenable.value.latest!;
    expect(entry.state, QueuedCaptureState.failed);
    expect(entry.styledJpegPath, isNull);
    expect(entry.savedFilePath, isNull);
    verifyNever(() => savePhoto(any(), filename: any(named: 'filename')));
    verify(() => topStatusController.show("Couldn't apply style")).called(1);
  });

  test(
    'save failure marks capture as failed even with successful style',
    () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/styled.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => left(StorageFailure(message: 'no perms')));

      queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: CameraStyle.s1_01);

      await pumpUntil(
        () => queue.listenable.value.latest?.state == QueuedCaptureState.failed,
      );

      final entry = queue.listenable.value.latest!;
      expect(entry.state, QueuedCaptureState.failed);
      expect(entry.styledJpegPath, '/tmp/styled.jpg');
      expect(entry.savedFilePath, isNull);
      verify(() => topStatusController.show("Couldn't save photo")).called(1);
    },
  );

  test(
    'null style still runs the pipeline (passthrough returns same path)',
    () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/raw.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: null);

      await pumpUntil(
        () =>
            queue.listenable.value.latest?.state ==
            QueuedCaptureState.completed,
      );

      final entry = queue.listenable.value.latest!;
      expect(entry.state, QueuedCaptureState.completed);
      expect(entry.savedFilePath, '/dcim/Klik/img1.jpg');
      verifyNever(() => topStatusController.show(any()));
    },
  );

  test('enqueue returns null when soft cap is exceeded', () {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) => Completer<Either<Failure, String>>().future);
    when(
      () => savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('asset'));

    for (var i = 0; i < 50; i++) {
      expect(
        queue.enqueue(rawJpegPath: '/tmp/r$i.jpg', style: null),
        isNotNull,
      );
    }
    expect(
      queue.enqueue(rawJpegPath: '/tmp/overflow.jpg', style: null),
      isNull,
    );
  });

  test(
    'worker continues to next capture after style failure on first',
    () async {
      var callCount = 0;
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          return left(CameraFailure(message: 'first fails'));
        }
        return right('/tmp/styled-2.jpg');
      });
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img2.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/r1.jpg', style: null);
      queue.enqueue(rawJpegPath: '/tmp/r2.jpg', style: null);

      await pumpUntil(() {
        final caps = queue.listenable.value.captures;
        return caps.length == 2 &&
            caps[0].state == QueuedCaptureState.failed &&
            caps[1].state == QueuedCaptureState.completed;
      });

      expect(
        queue.listenable.value.captures[1].savedFilePath,
        '/dcim/Klik/img2.jpg',
      );
      verify(() => topStatusController.show("Couldn't apply style")).called(1);
    },
  );

  test('singular in-flight sets sticky to "Developing…"', () async {
    final styleCompleter = Completer<Either<Failure, String>>();
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) => styleCompleter.future);
    when(
      () => savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: null);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.styling,
    );

    verify(
      () => topStatusController.setSticky('Developing…'),
    ).called(greaterThanOrEqualTo(1));

    styleCompleter.complete(right('/tmp/styled.jpg'));
    await pumpUntil(
      () =>
          queue.listenable.value.latest?.state == QueuedCaptureState.completed,
    );

    verify(
      () => topStatusController.setSticky(null),
    ).called(greaterThanOrEqualTo(1));
  });

  test('plural in-flight sets sticky to "Developing N photos…"', () async {
    final firstStyleCompleter = Completer<Either<Failure, String>>();
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((inv) {
      final path = inv.namedArguments[#jpegPath] as String;
      if (path == '/tmp/r1.jpg') return firstStyleCompleter.future;
      return Future.value(right('/tmp/styled.jpg'));
    });
    when(
      () => savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/img.jpg'));

    queue.enqueue(rawJpegPath: '/tmp/r1.jpg', style: null);
    queue.enqueue(rawJpegPath: '/tmp/r2.jpg', style: null);
    queue.enqueue(rawJpegPath: '/tmp/r3.jpg', style: null);

    // After the third enqueue, three captures are in flight (1 styling + 2 pending).
    await Future<void>.delayed(const Duration(milliseconds: 50));
    verify(
      () => topStatusController.setSticky('Developing 3 photos…'),
    ).called(greaterThanOrEqualTo(1));

    firstStyleCompleter.complete(right('/tmp/styled-1.jpg'));
    await pumpUntil(
      () => queue.listenable.value.captures.every(
        (c) => c.state == QueuedCaptureState.completed,
      ),
    );

    verify(
      () => topStatusController.setSticky(null),
    ).called(greaterThanOrEqualTo(1));
  });

  test('style failure on lone capture clears sticky', () async {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => left(CameraFailure(message: 'shader bork')));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: null);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.failed,
    );

    // Transient error toast still fires (existing behavior).
    verify(() => topStatusController.show("Couldn't apply style")).called(1);
    // Sticky must end at null because the failed capture is no longer in flight.
    verify(
      () => topStatusController.setSticky(null),
    ).called(greaterThanOrEqualTo(1));
  });

  group('persistent manifest', () {
    test('enqueue writes the new in-flight capture to the store', () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/styled.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
      await pumpUntil(() => writeCalls.isNotEmpty);
      expect(writeCalls, hasLength(1));
      expect(writeCalls.first, hasLength(1));
      expect(writeCalls.first.single.id, startsWith('cap-'));
      expect(writeCalls.first.single.rawJpegPath, '/tmp/CAP123.jpg');
      expect(writeCalls.first.single.style, CameraStyle.s1_01);
    });

    test('pending → styling transition does NOT trigger a write', () async {
      final styleGate = Completer<Either<Failure, String>>();
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) => styleGate.future);
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
      await pumpUntil(() => writeCalls.isNotEmpty);
      final writesAfterEnqueue = writeCalls.length;
      expect(writesAfterEnqueue, 1);

      styleGate.complete(right('/tmp/styled.jpg'));
      await pumpUntil(
        () =>
            queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );

      expect(writeCalls.length - writesAfterEnqueue, 1);
    });

    test('terminal completed write has zero in-flight entries', () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/styled.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
      await pumpUntil(
        () =>
            queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );
      expect(writeCalls, hasLength(2));
      expect(writeCalls.last, isEmpty);
    });

    test(
      'terminal failed (style error) write has zero in-flight entries',
      () async {
        when(
          () => applyStyle(
            jpegPath: any(named: 'jpegPath'),
            style: any(named: 'style'),
          ),
        ).thenAnswer((_) async => left(StorageFailure(message: 'boom')));

        queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
        await pumpUntil(
          () =>
              queue.listenable.value.captures.first.state ==
              QueuedCaptureState.failed,
        );

        expect(writeCalls, hasLength(2));
        expect(writeCalls.last, isEmpty);
      },
    );

    test('save call uses deterministic filename from rawJpegPath', () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/styled.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(
        rawJpegPath: '/data/cache/CAP1735123456789.jpg',
        style: CameraStyle.s1_01,
      );
      await pumpUntil(
        () =>
            queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );

      verify(
        () => savePhoto(any(), filename: 'Klik_CAP1735123456789'),
      ).called(1);
    });

    test('store is not called for transient UI updates', () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => right('/tmp/styled.jpg'));
      when(
        () => savePhoto(any(), filename: any(named: 'filename')),
      ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

      queue.enqueue(rawJpegPath: '/tmp/CAP1.jpg', style: CameraStyle.s1_01);
      await pumpUntil(
        () =>
            queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );
      expect(writeCalls, hasLength(2));
    });
  });
}
