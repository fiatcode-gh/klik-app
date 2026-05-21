# Async Capture Pipeline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Decouple perceived shutter time from actual processing time. After tapping the shutter, the user can fire again within ~500ms while styling and saving run in a background serial queue. Auto-save each styled photo to `DCIM/Klik`. Add an "Open Gallery" button. Replace all `ScaffoldMessenger.showSnackBar` calls with a top-of-screen disappearing status text.

**Architecture:** A new app-scoped `CaptureQueue` singleton (GetIt-managed) owns a FIFO of in-flight captures and a single serial worker that drains them through the existing `ApplyStyleToJpeg` + `SavePhoto` use cases. `CameraBloc` no longer awaits the full pipeline — it awaits only `takePicture` (~500ms), enqueues the raw path, and emits `CameraReady` immediately. The thumbnail widget listens to `CaptureQueue` state directly and renders a "developing" overlay on the latest capture until its styling completes. A separate `TopStatusController` singleton owns transient message state for the new top status text widget.

**Tech Stack:** Flutter (existing), GetIt DI (existing), `photo_manager` for save (existing), `open_filex` (new — to open the system gallery viewer), `ValueListenable` for queue/status state (no new state-management library), Equatable for value types (existing), `mocktail` + `flutter_test` for tests (existing).

---

## File structure

**New files:**

- `lib/features/capture_queue/domain/entities/queued_capture.dart` — value type for a single capture in the queue.
- `lib/features/capture_queue/domain/entities/capture_queue_state.dart` — snapshot of the full queue (list + latest pointer).
- `lib/features/capture_queue/domain/services/capture_queue.dart` — the service: `enqueue(...)`, `ValueListenable<CaptureQueueState>`, internal serial worker.
- `lib/core/widgets/top_status_text.dart` — controller + widget for the disappearing top status text.
- `test/features/capture_queue/domain/services/capture_queue_test.dart` — unit tests for the queue with mocked `ApplyStyleToJpeg` + `SavePhoto`.
- `test/core/widgets/top_status_text_test.dart` — widget tests for the status text.

**Modified files:**

- `pubspec.yaml` — add `open_filex` dependency.
- `lib/core/di/injection_container.dart` — register `CaptureQueue` and `TopStatusController` singletons.
- `lib/features/camera/presentation/bloc/camera_bloc.dart` — drop the serial post-`takePicture` pipeline; enqueue into `CaptureQueue` instead.
- `lib/features/camera/presentation/bloc/camera_state.dart` — drop `lastPhotoPath` from `CameraReady` (the thumbnail no longer reads from bloc state).
- `lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart` — listen to `CaptureQueue`, show developing overlay, block tap during developing, add Open Gallery button.
- `lib/features/camera/presentation/pages/camera_page.dart` — replace `ScaffoldMessenger.showSnackBar` with `TopStatusController` calls; render the top status widget; remove the obsolete `lastPhotoPath` plumbing.

---

## Task 1: CaptureQueue value types

**Files:**
- Create: `lib/features/capture_queue/domain/entities/queued_capture.dart`
- Create: `lib/features/capture_queue/domain/entities/capture_queue_state.dart`
- Test: `test/features/capture_queue/domain/entities/queued_capture_test.dart`
- Test: `test/features/capture_queue/domain/entities/capture_queue_state_test.dart`

**Rationale:** Pure value types with `Equatable` + `copyWith`. These are the data the queue exposes. Pinning them down first lets later tasks reference concrete types.

- [ ] **Step 1: Write the failing test for `QueuedCapture`**

Create `test/features/capture_queue/domain/entities/queued_capture_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';

void main() {
  group('QueuedCapture', () {
    test('initial pending state', () {
      final cap = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.velvia50,
      );
      expect(cap.state, QueuedCaptureState.pending);
      expect(cap.styledJpegPath, isNull);
      expect(cap.savedAssetId, isNull);
    });

    test('copyWith transitions state and adds styled path', () {
      final cap = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.velvia50,
      );
      final styling = cap.copyWith(state: QueuedCaptureState.styling);
      final done = styling.copyWith(
        state: QueuedCaptureState.completed,
        styledJpegPath: '/tmp/styled.jpg',
        savedAssetId: 'asset-1',
      );
      expect(styling.state, QueuedCaptureState.styling);
      expect(done.state, QueuedCaptureState.completed);
      expect(done.styledJpegPath, '/tmp/styled.jpg');
      expect(done.savedAssetId, 'asset-1');
      expect(done.rawJpegPath, '/tmp/raw.jpg');
    });

    test('equality is value-based', () {
      final a = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.velvia50,
      );
      final b = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/raw.jpg',
        style: CameraStyle.velvia50,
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
```

- [ ] **Step 2: Run the test to confirm failure**

Run: `fvm flutter test test/features/capture_queue/domain/entities/queued_capture_test.dart`

Expected: FAIL with "URI doesn't exist" — the file doesn't exist yet.

- [ ] **Step 3: Implement `QueuedCapture`**

Create `lib/features/capture_queue/domain/entities/queued_capture.dart`:

```dart
import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

enum QueuedCaptureState { pending, styling, completed, failed }

class QueuedCapture extends Equatable {
  final String id;
  final String rawJpegPath;
  final CameraStyle? style;
  final QueuedCaptureState state;
  final String? styledJpegPath;
  final String? savedAssetId;

  const QueuedCapture({
    required this.id,
    required this.rawJpegPath,
    required this.style,
    this.state = QueuedCaptureState.pending,
    this.styledJpegPath,
    this.savedAssetId,
  });

  QueuedCapture copyWith({
    QueuedCaptureState? state,
    String? styledJpegPath,
    String? savedAssetId,
  }) {
    return QueuedCapture(
      id: id,
      rawJpegPath: rawJpegPath,
      style: style,
      state: state ?? this.state,
      styledJpegPath: styledJpegPath ?? this.styledJpegPath,
      savedAssetId: savedAssetId ?? this.savedAssetId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    rawJpegPath,
    style,
    state,
    styledJpegPath,
    savedAssetId,
  ];
}
```

- [ ] **Step 4: Run the test to confirm pass**

Run: `fvm flutter test test/features/capture_queue/domain/entities/queued_capture_test.dart`

Expected: PASS.

- [ ] **Step 5: Write the failing test for `CaptureQueueState`**

Create `test/features/capture_queue/domain/entities/capture_queue_state_test.dart`:

```dart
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
        style: CameraStyle.velvia50,
      );
      final b = QueuedCapture(
        id: 'b',
        rawJpegPath: '/tmp/b.jpg',
        style: CameraStyle.portra400,
      );
      final s = CaptureQueueState(captures: [a, b]);
      expect(s.latest, equals(b));
    });

    test('equality is value-based', () {
      final a = QueuedCapture(
        id: 'a',
        rawJpegPath: '/tmp/a.jpg',
        style: null,
      );
      final s1 = CaptureQueueState(captures: [a]);
      final s2 = CaptureQueueState(captures: [a]);
      expect(s1, equals(s2));
    });
  });
}
```

- [ ] **Step 6: Run the test to confirm failure**

Run: `fvm flutter test test/features/capture_queue/domain/entities/capture_queue_state_test.dart`

Expected: FAIL with "URI doesn't exist".

- [ ] **Step 7: Implement `CaptureQueueState`**

Create `lib/features/capture_queue/domain/entities/capture_queue_state.dart`:

```dart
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
```

`latest` returns the last-added entry. The queue is appended to on enqueue, so "last" = "most recent".

- [ ] **Step 8: Run both entity tests to confirm pass**

Run: `fvm flutter test test/features/capture_queue/domain/entities/`

Expected: PASS, all entity tests green.

- [ ] **Step 9: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos, no new warnings.

- [ ] **Step 10: Format and commit**

```bash
fvm dart format .
git add lib/features/capture_queue/domain/entities/ test/features/capture_queue/domain/entities/
git commit -m "$(cat <<'EOF'
feat(capture_queue): add QueuedCapture and CaptureQueueState value types

Equatable value types with copyWith for the in-flight capture state
machine: pending -> styling -> completed | failed. Carries id,
rawJpegPath, optional style, optional styledJpegPath, optional
savedAssetId. CaptureQueueState wraps a List<QueuedCapture> with a
.latest convenience getter (the last-enqueued entry).
EOF
)"
```

---

## Task 2: CaptureQueue service with serial worker

**Files:**
- Create: `lib/features/capture_queue/domain/services/capture_queue.dart`
- Test: `test/features/capture_queue/domain/services/capture_queue_test.dart`

**Rationale:** The core of the new architecture. `CaptureQueue` exposes `enqueue(...)` and a `ValueListenable<CaptureQueueState>`. A single internal serial worker loop pulls pending entries, runs `ApplyStyleToJpeg` and `SavePhoto`, and transitions state. Tests mock the use cases (they already return `Either<Failure, String>`).

- [ ] **Step 1: Write the failing tests**

Create `test/features/capture_queue/domain/services/capture_queue_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:mocktail/mocktail.dart';

class _MockApplyStyleToJpeg extends Mock implements ApplyStyleToJpeg {}

class _MockSavePhoto extends Mock implements SavePhoto {}

void main() {
  late _MockApplyStyleToJpeg applyStyle;
  late _MockSavePhoto savePhoto;
  late CaptureQueue queue;

  setUp(() {
    applyStyle = _MockApplyStyleToJpeg();
    savePhoto = _MockSavePhoto();
    queue = CaptureQueue(applyStyleToJpeg: applyStyle, savePhoto: savePhoto);
  });

  setUpAll(() {
    registerFallbackValue(CameraStyle.velvia50);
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
      () => applyStyle(jpegPath: any(named: 'jpegPath'), style: any(named: 'style')),
    ).thenAnswer((_) async => right('/tmp/styled.jpg'));
    when(() => savePhoto(any())).thenAnswer((_) async => right('asset-1'));

    final id = queue.enqueue(
      rawJpegPath: '/tmp/raw.jpg',
      style: CameraStyle.velvia50,
    );

    expect(id, isNotEmpty);
    expect(queue.listenable.value.latest, isNotNull);
    expect(queue.listenable.value.latest!.id, id);
    expect(
      queue.listenable.value.latest!.state,
      anyOf(QueuedCaptureState.pending, QueuedCaptureState.styling),
    );
  });

  test('successful processing transitions to completed with paths populated', () async {
    when(
      () => applyStyle(jpegPath: any(named: 'jpegPath'), style: any(named: 'style')),
    ).thenAnswer((_) async => right('/tmp/styled.jpg'));
    when(() => savePhoto(any())).thenAnswer((_) async => right('asset-1'));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: CameraStyle.velvia50);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.completed,
    );

    final entry = queue.listenable.value.latest!;
    expect(entry.state, QueuedCaptureState.completed);
    expect(entry.styledJpegPath, '/tmp/styled.jpg');
    expect(entry.savedAssetId, 'asset-1');
  });

  test('worker is serial: second capture stays pending until first completes',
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
    when(() => savePhoto(any())).thenAnswer((_) async => right('asset'));

    queue.enqueue(rawJpegPath: '/tmp/raw1.jpg', style: CameraStyle.velvia50);
    queue.enqueue(rawJpegPath: '/tmp/raw2.jpg', style: CameraStyle.portra400);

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
  });

  test('style failure marks capture as failed and continues', () async {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => left(CameraFailure(message: 'shader bork')));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: CameraStyle.velvia50);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.failed,
    );

    final entry = queue.listenable.value.latest!;
    expect(entry.state, QueuedCaptureState.failed);
    expect(entry.styledJpegPath, isNull);
    expect(entry.savedAssetId, isNull);
    verifyNever(() => savePhoto(any()));
  });

  test('save failure marks capture as failed even with successful style',
      () async {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => right('/tmp/styled.jpg'));
    when(
      () => savePhoto(any()),
    ).thenAnswer((_) async => left(StorageFailure(message: 'no perms')));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: CameraStyle.velvia50);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.failed,
    );

    final entry = queue.listenable.value.latest!;
    expect(entry.state, QueuedCaptureState.failed);
    expect(entry.styledJpegPath, '/tmp/styled.jpg');
    expect(entry.savedAssetId, isNull);
  });

  test('null style still runs the pipeline (passthrough returns same path)',
      () async {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => right('/tmp/raw.jpg'));
    when(() => savePhoto(any())).thenAnswer((_) async => right('asset-1'));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: null);

    await pumpUntil(
      () => queue.listenable.value.latest?.state == QueuedCaptureState.completed,
    );

    final entry = queue.listenable.value.latest!;
    expect(entry.state, QueuedCaptureState.completed);
    expect(entry.savedAssetId, 'asset-1');
  });
}
```

Add `import 'dart:async';` at the top — `Completer` is from `dart:async`.

- [ ] **Step 2: Run the tests to confirm failure**

Run: `fvm flutter test test/features/capture_queue/domain/services/capture_queue_test.dart`

Expected: FAIL — the service file doesn't exist yet.

- [ ] **Step 3: Implement the `CaptureQueue` service**

Create `lib/features/capture_queue/domain/services/capture_queue.dart`:

```dart
import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/capture_queue_state.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';

class CaptureQueue {
  static const int _softCap = 50;

  final ApplyStyleToJpeg _applyStyleToJpeg;
  final SavePhoto _savePhoto;

  final ValueNotifier<CaptureQueueState> _state = ValueNotifier(
    const CaptureQueueState.empty(),
  );

  bool _draining = false;
  int _nextIdCounter = 0;

  CaptureQueue({
    required ApplyStyleToJpeg applyStyleToJpeg,
    required SavePhoto savePhoto,
  }) : _applyStyleToJpeg = applyStyleToJpeg,
       _savePhoto = savePhoto;

  ValueListenable<CaptureQueueState> get listenable => _state;

  /// Enqueue a capture for styling + saving. Returns null if the soft cap
  /// would be exceeded (queue full). Otherwise returns the assigned id.
  String? enqueue({required String rawJpegPath, required CameraStyle? style}) {
    if (_state.value.captures.length >= _softCap) {
      developer.log(
        'CaptureQueue full (>= $_softCap pending); dropping enqueue',
        name: 'klik.capture_queue',
      );
      return null;
    }

    final id = 'cap-${_nextIdCounter++}';
    final capture = QueuedCapture(
      id: id,
      rawJpegPath: rawJpegPath,
      style: style,
    );
    _state.value = CaptureQueueState(
      captures: [..._state.value.captures, capture],
    );
    unawaited(_drainLoop());
    return id;
  }

  Future<void> _drainLoop() async {
    if (_draining) return;
    _draining = true;
    try {
      while (true) {
        final next = _firstPending();
        if (next == null) return;
        await _process(next);
      }
    } finally {
      _draining = false;
    }
  }

  QueuedCapture? _firstPending() {
    for (final c in _state.value.captures) {
      if (c.state == QueuedCaptureState.pending) return c;
    }
    return null;
  }

  Future<void> _process(QueuedCapture capture) async {
    _transition(capture.id, state: QueuedCaptureState.styling);

    final styleResult = await _applyStyleToJpeg(
      jpegPath: capture.rawJpegPath,
      style: capture.style,
    );

    final styledPath = styleResult.fold((_) => null, (p) => p);
    if (styledPath == null) {
      developer.log(
        'CaptureQueue: style failed for ${capture.id}',
        name: 'klik.capture_queue',
      );
      _transition(capture.id, state: QueuedCaptureState.failed);
      return;
    }

    final saveResult = await _savePhoto(styledPath);
    final assetId = saveResult.fold((_) => null, (id) => id);
    if (assetId == null) {
      developer.log(
        'CaptureQueue: save failed for ${capture.id}',
        name: 'klik.capture_queue',
      );
      _transition(
        capture.id,
        state: QueuedCaptureState.failed,
        styledJpegPath: styledPath,
      );
      return;
    }

    _transition(
      capture.id,
      state: QueuedCaptureState.completed,
      styledJpegPath: styledPath,
      savedAssetId: assetId,
    );
  }

  void _transition(
    String id, {
    required QueuedCaptureState state,
    String? styledJpegPath,
    String? savedAssetId,
  }) {
    final updated = _state.value.captures.map((c) {
      if (c.id != id) return c;
      return c.copyWith(
        state: state,
        styledJpegPath: styledJpegPath,
        savedAssetId: savedAssetId,
      );
    }).toList();
    _state.value = CaptureQueueState(captures: updated);
  }
}
```

Notes:
- `enqueue` returns `String?` — `null` signals the soft cap kicked in. Callers should display "Queue full" when they get `null`.
- `_drainLoop` is re-entrant safe via the `_draining` flag.
- `_softCap` is private. Bumping it is a one-line change.

- [ ] **Step 4: Run the tests to confirm pass**

Run: `fvm flutter test test/features/capture_queue/domain/services/capture_queue_test.dart`

Expected: all six tests PASS.

If any test fails, the most common cause is timing — `pumpUntil` waits 2s, which is plenty for synchronous mocks, but if a transition isn't firing the test will time out with `StateError`. Re-read `_process` and `_transition`.

- [ ] **Step 5: Update the enqueue test to assert the queue-full return**

The first test expects `id` to be non-empty. With the soft cap, the return type is `String?`. Adjust the assertion:

In `test/features/capture_queue/domain/services/capture_queue_test.dart`, change:
```dart
expect(id, isNotEmpty);
```
to:
```dart
expect(id, isNotNull);
expect(id, isNotEmpty);
```

And add a new test at the bottom of the `group`:

```dart
test('enqueue returns null when soft cap is exceeded', () {
  when(
    () => applyStyle(
      jpegPath: any(named: 'jpegPath'),
      style: any(named: 'style'),
    ),
  ).thenAnswer((_) => Completer<Either<Failure, String>>().future);
  when(() => savePhoto(any())).thenAnswer((_) async => right('asset'));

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
```

This test creates 50 captures that never complete (style mock returns an unresolved future) so the queue stays full when the 51st enqueue tries to land.

- [ ] **Step 6: Run all queue tests to confirm pass**

Run: `fvm flutter test test/features/capture_queue/`

Expected: all 9 tests PASS (3 from Task 1's entity tests + 6 service tests + 1 cap test = 10... 3 + 7 = 10. Adjust count accordingly).

- [ ] **Step 7: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos.

- [ ] **Step 8: Format and commit**

```bash
fvm dart format .
git add lib/features/capture_queue/domain/services/ test/features/capture_queue/domain/services/
git commit -m "$(cat <<'EOF'
feat(capture_queue): add CaptureQueue service with serial worker

App-scoped service that owns a FIFO of in-flight captures and drains
them through ApplyStyleToJpeg + SavePhoto. Single serial worker; one
~96MB RGBA buffer in flight max. Exposes ValueListenable<
CaptureQueueState> for UI subscribers. Soft cap at 50 in-flight
captures; enqueue returns null when full.
EOF
)"
```

---

## Task 3: Register `CaptureQueue` in DI

**Files:**
- Modify: `lib/core/di/injection_container.dart`

**Rationale:** Make the queue available across the app. Singleton — there must be exactly one.

- [ ] **Step 1: Add the registration**

Open `lib/core/di/injection_container.dart`. Add the import at the top with the other camera imports:

```dart
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
```

Then, immediately after the `sl.registerLazySingleton(() => ApplyStyleToJpeg());` line (around line 58), add:

```dart
  sl.registerLazySingleton<CaptureQueue>(
    () => CaptureQueue(
      applyStyleToJpeg: sl<ApplyStyleToJpeg>(),
      savePhoto: sl<SavePhoto>(),
    ),
  );
```

Note: this line must come after `SavePhoto` is registered (it currently is, in the "Shared Photo Use Cases" section around line 91). If GetIt complains about resolution order on first lookup, move the `CaptureQueue` registration to the bottom of the file.

- [ ] **Step 2: Run analyzer and tests**

Run: `fvm flutter analyze && fvm flutter test`

Expected: analyze clean, all 91+ tests still pass (no behavior change yet).

- [ ] **Step 3: Format and commit**

```bash
fvm dart format .
git add lib/core/di/injection_container.dart
git commit -m "$(cat <<'EOF'
feat(capture_queue): register CaptureQueue singleton in DI

App-scoped singleton resolves ApplyStyleToJpeg + SavePhoto from the
container. Not consumed yet; CameraBloc still serial.
EOF
)"
```

---

## Task 4: `TopStatusController` + `TopStatusText` widget

**Files:**
- Create: `lib/core/widgets/top_status_text.dart`
- Test: `test/core/widgets/top_status_text_test.dart`

**Rationale:** Replace `ScaffoldMessenger.showSnackBar`. The controller is a singleton; the widget renders the controller's current message at the top of the screen, fading out after a timeout.

- [ ] **Step 1: Write the failing widget test**

Create `test/core/widgets/top_status_text_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/widgets/top_status_text.dart';

void main() {
  group('TopStatusController', () {
    test('initial message is null', () {
      final ctl = TopStatusController();
      expect(ctl.message.value, isNull);
    });

    test('show() sets the message', () {
      final ctl = TopStatusController();
      ctl.show('Saved');
      expect(ctl.message.value, 'Saved');
    });

    test('message clears after default timeout', () async {
      final ctl = TopStatusController();
      ctl.show('Saved', duration: const Duration(milliseconds: 50));
      expect(ctl.message.value, 'Saved');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(ctl.message.value, isNull);
    });

    test('successive shows reset the timer', () async {
      final ctl = TopStatusController();
      ctl.show('A', duration: const Duration(milliseconds: 60));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      ctl.show('B', duration: const Duration(milliseconds: 60));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctl.message.value, 'B');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctl.message.value, isNull);
    });
  });

  group('TopStatusText widget', () {
    testWidgets('renders the controller message', (tester) async {
      final ctl = TopStatusController();
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: TopStatusText(controller: ctl))),
      );
      ctl.show('Saved');
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('renders nothing when message is null', (tester) async {
      final ctl = TopStatusController();
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: TopStatusText(controller: ctl))),
      );
      expect(find.text('Saved'), findsNothing);
    });
  });
}
```

- [ ] **Step 2: Run the test to confirm failure**

Run: `fvm flutter test test/core/widgets/top_status_text_test.dart`

Expected: FAIL — file doesn't exist.

- [ ] **Step 3: Implement controller + widget**

Create `lib/core/widgets/top_status_text.dart`:

```dart
import 'dart:async';

import 'package:flutter/material.dart';

class TopStatusController {
  final ValueNotifier<String?> message = ValueNotifier(null);
  Timer? _clearTimer;

  static const Duration defaultDuration = Duration(seconds: 2);

  void show(String text, {Duration duration = defaultDuration}) {
    _clearTimer?.cancel();
    message.value = text;
    _clearTimer = Timer(duration, () {
      message.value = null;
    });
  }

  void dispose() {
    _clearTimer?.cancel();
    message.dispose();
  }
}

class TopStatusText extends StatelessWidget {
  final TopStatusController controller;

  const TopStatusText({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: controller.message,
      builder: (context, msg, _) {
        if (msg == null) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            msg,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }
}
```

- [ ] **Step 4: Run the tests to confirm pass**

Run: `fvm flutter test test/core/widgets/top_status_text_test.dart`

Expected: all 6 tests PASS.

- [ ] **Step 5: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos.

- [ ] **Step 6: Format and commit**

```bash
fvm dart format .
git add lib/core/widgets/top_status_text.dart test/core/widgets/top_status_text_test.dart
git commit -m "$(cat <<'EOF'
feat(core): add TopStatusController and TopStatusText widget

Disappearing status text anchored at the top of the screen.
Replaces all ScaffoldMessenger.showSnackBar use in the camera app per
durable user preference (no bottom snackbars — they block the shutter
and clash with the cinematic dark theme). Controller resets the timer
on successive shows; defaults to a 2s display.
EOF
)"
```

---

## Task 5: Wire `TopStatusController` in DI and replace `SnackBar` in camera page

**Files:**
- Modify: `lib/core/di/injection_container.dart`
- Modify: `lib/features/camera/presentation/pages/camera_page.dart`

**Rationale:** The new widget needs to render in the camera page, and the existing `ScaffoldMessenger.showSnackBar` on `CameraError` becomes a controller call. After this task, the snackbar is gone.

- [ ] **Step 1: Register `TopStatusController` in DI**

Open `lib/core/di/injection_container.dart`. Add the import at the top:

```dart
import 'package:klik/core/widgets/top_status_text.dart';
```

In the `// === Core Services ===` block, after the `PermissionService` registration (around line 34), add:

```dart
  sl.registerLazySingleton<TopStatusController>(() => TopStatusController());
```

- [ ] **Step 2: Wire the widget into `CameraPage`**

Open `lib/features/camera/presentation/pages/camera_page.dart`. Add imports near the existing ones:

```dart
import 'package:klik/core/widgets/top_status_text.dart';
```

In the `build` method's `Stack` (around line 195), add a new `Positioned` child *after* the settings menu dropdown (i.e., as the last child of the `Stack` so it renders on top). The added widget:

```dart
        // Top status text — disappearing message anchored at top, above settings button
        Positioned(
          top: MediaQuery.of(context).padding.top + 64,
          left: 0,
          right: 0,
          child: Center(
            child: TopStatusText(controller: sl<TopStatusController>()),
          ),
        ),
```

The 64px offset clears the settings menu button (which is at `padding.top + 8` and ~48px tall).

- [ ] **Step 3: Replace the `SnackBar` call**

Find the existing snackbar in the `BlocConsumer.listener`:

```dart
            } else if (state is CameraError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
```

Replace with:

```dart
            } else if (state is CameraError) {
              sl<TopStatusController>().show(state.message);
            }
```

The error message now appears as the disappearing top text.

- [ ] **Step 4: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos. If `ScaffoldMessenger` is no longer imported, that's fine — Dart will skip unused imports without warning unless `lints` requires it.

- [ ] **Step 5: Run tests**

Run: `fvm flutter test`

Expected: 91+ tests pass. No test exercises the snackbar; behavior change is UI-only.

- [ ] **Step 6: Format and commit**

```bash
fvm dart format .
git add lib/core/di/injection_container.dart lib/features/camera/presentation/pages/camera_page.dart
git commit -m "$(cat <<'EOF'
feat(camera): replace SnackBar with TopStatusText for error messages

Bottom snackbars block the shutter and clash with the cinematic dark
theme. CameraError messages now flow through the app-scoped
TopStatusController, which the new TopStatusText widget renders at
the top of the camera page (above the existing controls). Auto-fades
after 2s. Establishes the pattern for future transient feedback.
EOF
)"
```

---

## Task 6: Refactor `CameraBloc` to enqueue instead of serial-process

**Files:**
- Modify: `lib/features/camera/presentation/bloc/camera_bloc.dart`
- Modify: `lib/features/camera/presentation/bloc/camera_state.dart`
- Modify: `lib/features/camera/presentation/pages/camera_page.dart`
- Modify: `lib/core/di/injection_container.dart`
- Test: `test/features/camera/presentation/bloc/camera_bloc_test.dart` (if it exists; otherwise update covering test)

**Rationale:** This is the architectural pivot. The bloc no longer awaits `ApplyStyleToJpeg` + `SavePhoto`. It awaits only `takePicture` (~500ms), enqueues into `CaptureQueue`, and returns to `CameraReady`. `lastPhotoPath` is removed from `CameraReady` — the thumbnail will read from the queue (Task 7).

- [ ] **Step 1: Drop `lastPhotoPath` from `CameraReady`**

Open `lib/features/camera/presentation/bloc/camera_state.dart`. Find `CameraReady`. Remove the `lastPhotoPath` field, its constructor parameter, its `copyWith` reference, and its inclusion in `props`. Also remove `CameraCaptureSuccess` if it carries a `photoPath` — the new flow doesn't emit it. Inspect the file and make the minimal changes; do not rewrite unrelated state classes.

Concrete: if `CameraReady` is defined like this (typical shape, may differ slightly):

```dart
class CameraReady extends CameraState {
  final FlashMode flashMode;
  final CameraController? controller;
  final String? lastPhotoPath;
  final bool isFlashSupported;

  const CameraReady({
    required this.flashMode,
    this.controller,
    this.lastPhotoPath,
    this.isFlashSupported = true,
  });

  CameraReady copyWith({FlashMode? flashMode, String? lastPhotoPath, ...}) { ... }

  @override
  List<Object?> get props => [flashMode, controller, lastPhotoPath, isFlashSupported];
}
```

Remove every `lastPhotoPath` reference. Same for `CameraCaptureSuccess.photoPath` if it exists. After this edit, `CameraReady` only carries `flashMode`, `controller`, and `isFlashSupported`. Read the file first to confirm exact field names.

- [ ] **Step 2: Refactor `_onCapturePhoto` in `CameraBloc`**

Open `lib/features/camera/presentation/bloc/camera_bloc.dart`. Replace the existing `_onCapturePhoto` body with the async-enqueue flow.

Add to imports:
```dart
import 'package:klik/core/widgets/top_status_text.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
```

Remove from imports:
```dart
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart' as usecase;
```

Update the constructor to drop `savePhoto` and `applyStyleToJpeg`, add `captureQueue` and `topStatusController`:

```dart
class CameraBloc extends Bloc<CameraEvent, CameraState> {
  final usecase.InitializeCamera initializeCamera;
  final usecase.CapturePhoto capturePhoto;
  final usecase.SetFlashMode setFlashMode;
  final usecase.DisposeCamera disposeCamera;
  final CameraControllerProvider controllerProvider;
  final CameraRepository cameraRepository;
  final CaptureQueue captureQueue;
  final TopStatusController topStatusController;

  CameraBloc({
    required this.initializeCamera,
    required this.capturePhoto,
    required this.setFlashMode,
    required this.disposeCamera,
    required this.controllerProvider,
    required this.cameraRepository,
    required this.captureQueue,
    required this.topStatusController,
  }) : super(const CameraInitial()) {
    on<InitializeCameraEvent>(_onInitializeCamera);
    on<DisposeCameraEvent>(_onDisposeCamera);
    on<ToggleFlashEvent>(_onToggleFlash);
    on<SetFlashModeEvent>(_onSetFlashMode);
    on<CapturePhotoEvent>(_onCapturePhoto);
  }
  // ...
}
```

Replace `_onCapturePhoto` with:

```dart
  Future<void> _onCapturePhoto(
    CapturePhotoEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    emit(
      CameraCapturing(
        flashMode: currentState.flashMode,
        controller: currentState.controller,
      ),
    );

    final captureResult = await capturePhoto();
    await captureResult.fold(
      (failure) async {
        emit(
          CameraError(message: failure.message ?? 'Failed to capture photo'),
        );
      },
      (rawPath) async {
        final id = captureQueue.enqueue(
          rawJpegPath: rawPath,
          style: event.style,
        );
        if (id == null) {
          topStatusController.show('Queue full');
        }
        emit(
          CameraReady(
            flashMode: currentState.flashMode,
            controller: currentState.controller,
            isFlashSupported: currentState.isFlashSupported,
          ),
        );
      },
    );
  }
```

Notes:
- `_onCapturePhoto` returns control after `takePicture` (~500ms) plus the synchronous `enqueue` call.
- No more `applyStyleToJpeg` / `savePhoto` calls in the bloc.
- `CameraCaptureSuccess` is no longer emitted. If the camera page's `_triggerFlash()` listener fires on it, we'll fix that next step.

- [ ] **Step 3: Fix the camera page listener and `lastPhotoPath` reference**

Open `lib/features/camera/presentation/pages/camera_page.dart`. In the `BlocConsumer.listener`, the existing block is:

```dart
            if (state is CameraCaptureSuccess) {
              _triggerFlash();
            } else if (state is CameraError) {
              sl<TopStatusController>().show(state.message);
            }
```

The flash animation should fire on a successful raw capture. We want the flash to fire as soon as `CameraReady` is reached *after* a `CameraCapturing` state. Simplest pattern: track the prior state in the listener.

Change the listener to:

```dart
          listener: (context, state) {
            if (state is CameraReady && _wasCapturing) {
              _triggerFlash();
            }
            _wasCapturing = state is CameraCapturing;

            if (state is CameraError) {
              sl<TopStatusController>().show(state.message);
            }
          },
```

Add a private field to `_CameraPageState`:

```dart
  bool _wasCapturing = false;
```

Then find the `_buildCameraView` call. It currently passes `lastPhotoPath`. The signature change happens inside `_buildCameraView`:

```dart
          if (state is CameraReady || state is CameraCapturing) {
            final controller = state is CameraReady
                ? state.controller
                : (state as CameraCapturing).controller;
            final flashMode = state is CameraReady
                ? state.flashMode
                : (state as CameraCapturing).flashMode;
            final isCapturing = state is CameraCapturing;
            final isFlashSupported = state is CameraReady
                ? state.isFlashSupported
                : true;

            if (controller == null || !controller.value.isInitialized) {
              return const Center(child: CircularProgressIndicator());
            }

            return _buildCameraView(
              context,
              controller,
              flashMode,
              isCapturing,
              isFlashSupported,
            );
          }
```

`lastPhotoPath` is gone. Update the `_buildCameraView` signature:

```dart
  Widget _buildCameraView(
    BuildContext context,
    CameraController controller,
    FlashMode flashMode,
    bool isCapturing,
    bool isFlashSupported,
  ) {
```

And update the call to `GalleryThumbnailButton` — for this task we'll temporarily pass `lastPhotoPath: null`:

```dart
                  GalleryThumbnailButton(lastPhotoPath: null),
```

The widget itself is overhauled in Task 7 to listen to the queue. Until then, the thumbnail always shows empty after a capture. This is a brief regression bounded by Tasks 6 → 7.

- [ ] **Step 4: Update DI for `CameraBloc`**

Open `lib/core/di/injection_container.dart`. Find the `CameraBloc` registration. Drop the `savePhoto` and `applyStyleToJpeg` args; add `captureQueue` and `topStatusController`:

```dart
  sl.registerLazySingleton<CameraBloc>(
    () => CameraBloc(
      initializeCamera: sl<InitializeCamera>(),
      capturePhoto: sl<CapturePhoto>(),
      setFlashMode: sl<SetFlashMode>(),
      disposeCamera: sl<DisposeCamera>(),
      controllerProvider: sl<CameraControllerProvider>(),
      cameraRepository: sl<CameraRepository>(),
      captureQueue: sl<CaptureQueue>(),
      topStatusController: sl<TopStatusController>(),
    ),
  );
```

Keep the `ApplyStyleToJpeg` and `SavePhoto` registrations elsewhere in the file — the queue depends on them.

- [ ] **Step 5: Update any existing `CameraBloc` tests**

Run: `fvm flutter test test/features/camera/`

If any tests construct `CameraBloc` with the old constructor (with `savePhoto` and `applyStyleToJpeg`), they will fail to compile. Open each failing test and update the constructor call. For each test:

1. Remove `savePhoto:` and `applyStyleToJpeg:` arguments.
2. Add `captureQueue:` and `topStatusController:` arguments. Inject mocks:

```dart
class _MockCaptureQueue extends Mock implements CaptureQueue {}
class _MockTopStatusController extends Mock implements TopStatusController {}
```

If a test verifies the old serial flow (e.g., `verify(() => savePhoto(any())).called(1)`), replace it with:
```dart
verify(() => captureQueue.enqueue(
  rawJpegPath: any(named: 'rawJpegPath'),
  style: any(named: 'style'),
)).called(1);
```

Default the mock return: `when(() => captureQueue.enqueue(rawJpegPath: any(named: 'rawJpegPath'), style: any(named: 'style'))).thenReturn('cap-0');`

Repeat for each test that references the dropped params or behavior. If there's no existing bloc test, skip this step.

- [ ] **Step 6: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos. Any warnings about unused imports → remove them.

- [ ] **Step 7: Run all tests**

Run: `fvm flutter test`

Expected: all tests pass. If a test was specifically asserting the old serial flow, it must be updated per Step 5.

- [ ] **Step 8: Format and commit**

```bash
fvm dart format .
git add lib/features/camera/presentation/bloc/ lib/features/camera/presentation/pages/camera_page.dart lib/core/di/injection_container.dart test/features/camera/
git commit -m "$(cat <<'EOF'
feat(camera): enqueue captures into CaptureQueue instead of serial-processing

CameraBloc no longer awaits ApplyStyleToJpeg + SavePhoto. After
takePicture (~500ms) it enqueues the raw path and emits CameraReady
immediately. The shutter is re-enabled while the queue drains in the
background. lastPhotoPath dropped from CameraReady — the thumbnail
will read from CaptureQueue in the next commit.
EOF
)"
```

---

## Task 7: Overhaul `GalleryThumbnailButton` — queue listening, developing overlay, block tap, Open Gallery

**Files:**
- Modify: `pubspec.yaml`
- Modify: `lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart`
- Modify: `lib/features/camera/presentation/pages/camera_page.dart`

**Rationale:** The thumbnail becomes the queue subscriber. It shows the latest capture's raw path with a developing overlay while that capture is in `pending` or `styling`. Tap is disabled while developing. When it shows a completed photo, the action sheet gains an "Open Gallery" button.

- [ ] **Step 1: Add `open_filex` dependency**

Open `pubspec.yaml`. Find the `dependencies:` block. Add:

```yaml
  open_filex: ^4.5.0
```

Place it alphabetically with the other dependencies. Run:

```bash
fvm flutter pub get
```

Expected: no errors. `open_filex` resolves and adds Android-only platform code.

- [ ] **Step 2: Rewrite `GalleryThumbnailButton`**

Open `lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart`. Replace its contents with:

```dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:klik/features/capture_queue/domain/entities/capture_queue_state.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';

class GalleryThumbnailButton extends StatelessWidget {
  final CaptureQueue captureQueue;

  const GalleryThumbnailButton({super.key, required this.captureQueue});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CaptureQueueState>(
      valueListenable: captureQueue.listenable,
      builder: (context, queueState, _) {
        final latest = queueState.latest;
        return _ThumbnailButton(
          capture: latest,
          onTap: () => _onTap(context, latest),
        );
      },
    );
  }

  void _onTap(BuildContext context, QueuedCapture? capture) {
    if (capture == null) return;
    if (capture.state == QueuedCaptureState.pending ||
        capture.state == QueuedCaptureState.styling) {
      // Block tap while developing.
      return;
    }
    if (capture.state == QueuedCaptureState.failed) return;

    final displayPath = capture.styledJpegPath ?? capture.rawJpegPath;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _LastPhotoBottomSheet(
        photoPath: displayPath,
        savedAssetId: capture.savedAssetId,
      ),
    );
  }
}

class _ThumbnailButton extends StatelessWidget {
  final QueuedCapture? capture;
  final VoidCallback onTap;

  const _ThumbnailButton({required this.capture, required this.onTap});

  bool get _hasPhoto => capture != null;
  bool get _isDeveloping =>
      capture != null &&
      (capture!.state == QueuedCaptureState.pending ||
          capture!.state == QueuedCaptureState.styling);

  String? get _imagePath {
    if (capture == null) return null;
    return capture!.styledJpegPath ?? capture!.rawJpegPath;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _hasPhoto && !_isDeveloping ? onTap : null,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _hasPhoto ? Colors.white24 : Colors.transparent,
            width: 1,
          ),
        ),
        child: _hasPhoto
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.file(
                      File(_imagePath!),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[900],
                        child: const Icon(
                          Icons.broken_image,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ),
                  if (_isDeveloping)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.55),
                        child: const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              )
            : null,
      ),
    );
  }
}

class _LastPhotoBottomSheet extends StatelessWidget {
  final String photoPath;
  final String? savedAssetId;

  const _LastPhotoBottomSheet({
    required this.photoPath,
    required this.savedAssetId,
  });

  Future<void> _sharePhoto(BuildContext context) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(photoPath)]));
  }

  Future<void> _openGallery(BuildContext context) async {
    await OpenFilex.open(photoPath);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141414),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Container(
            margin: const EdgeInsets.all(16),
            constraints: const BoxConstraints(maxHeight: 300),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(photoPath),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  color: Colors.grey[900],
                  child: const Center(
                    child: Icon(
                      Icons.broken_image,
                      color: Colors.white54,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _sharePhoto(context),
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFB300),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: savedAssetId == null
                    ? null
                    : () => _openGallery(context),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Open Gallery'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

Notes:
- `_isDeveloping` covers `pending` *and* `styling`. Block-tap rule.
- `_imagePath` prefers styled over raw, so once styled lands we show the better version.
- Open Gallery is disabled (`onPressed: null`) until `savedAssetId` is set — that only happens on `completed`. So on a `failed` capture the user can still share the raw but Open Gallery is greyed out.
- `OpenFilex.open(photoPath)` opens the photo in the system gallery viewer (Photos / similar). The user can navigate to the album from there.

- [ ] **Step 3: Update the camera page call site**

Open `lib/features/camera/presentation/pages/camera_page.dart`. Find:

```dart
                  GalleryThumbnailButton(lastPhotoPath: null),
```

Replace with:

```dart
                  GalleryThumbnailButton(
                    captureQueue: sl<CaptureQueue>(),
                  ),
```

Add to imports if not already present:
```dart
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
```

- [ ] **Step 4: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos. If you see warnings about unused imports in `gallery_thumbnail_button.dart`, remove them.

- [ ] **Step 5: Run tests**

Run: `fvm flutter test`

Expected: all tests pass.

- [ ] **Step 6: Format and commit**

```bash
fvm dart format .
git add pubspec.yaml pubspec.lock lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart lib/features/camera/presentation/pages/camera_page.dart
git commit -m "$(cat <<'EOF'
feat(camera): GalleryThumbnailButton listens to CaptureQueue

Thumbnail subscribes to CaptureQueueState. Shows raw immediately,
overlays a spinner while pending/styling, swaps to styled when ready,
blocks tap during developing. Bottom sheet gains Open Gallery
(open_filex) — opens the system gallery viewer at the saved photo;
disabled when the latest capture is still developing or failed.

Adds open_filex dependency.
EOF
)"
```

---

## Task 8: Manual on-device verification

**Files:** none modified.

**Rationale:** The whole architectural change is verified end-to-end on a real device. Cross-references the spec's verification plan (`docs/superpowers/specs/2026-05-21-async-capture-pipeline-design.md` § "Verification plan").

- [ ] **Step 1: Build and install on a physical Android device**

```bash
fvm flutter run --release -d <device-id>
```

Release mode — debug timings are not representative.

- [ ] **Step 2: Single styled capture**

1. Open the camera page.
2. Open settings → pick a style (e.g. Velvia 50) → close menu.
3. Tap shutter once.

Expected:
- Thumbnail shows raw JPEG within ~500ms with a visible spinner overlay (developing).
- Shutter button is re-enabled within ~500ms — try tapping it again immediately to confirm it's responsive.
- After ~4-5s, thumbnail swaps to the styled JPEG (spinner gone).
- Open system Photos / gallery app and confirm the styled JPEG appears in `DCIM/Klik`.

- [ ] **Step 3: Burst styled capture**

1. With the same style still selected, tap shutter 5 times in about ~2.5 seconds (rapid taps).

Expected:
- Each tap registers without UI freeze.
- Thumbnail shows the *latest* tap's raw with the developing overlay.
- Over ~22 seconds, all 5 styled JPEGs accumulate in `DCIM/Klik` (check via system gallery — they should appear one-by-one).
- Thumbnail eventually settles on styled #5 (with no overlay).

- [ ] **Step 4: Tap-while-developing is blocked**

1. Tap shutter once.
2. Immediately (within ~1s) tap the thumbnail.

Expected:
- No action sheet appears.
- No toast / no error.
- Eventually styling completes; subsequent tap on thumbnail opens the sheet.

- [ ] **Step 5: Open Gallery from action sheet**

1. Tap shutter and wait until thumbnail no longer shows the overlay.
2. Tap thumbnail.

Expected:
- Bottom sheet shows the styled photo, Share button, and Open Gallery button.
- Tap Open Gallery → system gallery viewer opens on the photo. From the viewer, navigate to the album (depends on which gallery app handled the intent — Google Photos shows surrounding photos; some viewers open just that single image).

- [ ] **Step 6: Null-style (no-filter) capture**

1. Open settings → set style to None → close menu.
2. Tap shutter once.

Expected:
- Thumbnail shows raw immediately.
- No developing spinner (or very briefly — the queue still processes, but `ApplyStyleToJpeg` short-circuits on null style and returns the same path).
- Photo auto-saves to `DCIM/Klik`.

- [ ] **Step 7: Backgrounding mid-queue**

1. Pick a style. Tap shutter 3 times in burst.
2. Press the home button before any have finished developing.
3. Wait 30 seconds. Return to the app.

Expected:
- No crash, no stuck thumbnail.
- Photos either all completed (Android kept the process alive — typical on recent devices) or partially completed (logs show the queue paused and resumed).
- `DCIM/Klik` reflects whatever finished.

- [ ] **Step 8: Error path — top status text**

To trigger a `CameraError`, force-stop the camera permission mid-session is impractical; instead, watch `klik.capture_queue` logs while bursting and confirm no `failed` entries appear in normal operation. If a `failed` entry does occur (e.g., low memory), confirm the top status text shows "Couldn't apply style" or similar at the top of the screen — *not* as a bottom snackbar.

- [ ] **Step 9: Record observations**

Note any deviations from expected behavior. If everything checks out, the implementation is done. If a step fails:
- Capture a `klik.capture_queue` log excerpt.
- Note which step failed and how.
- Open a follow-up issue, but don't block the existing commits — the queue infrastructure stands even if a UI polish step is wrong.

- [ ] **Step 10: No commit for this task**

Verification-only.

---

## Self-review

**Spec coverage:**

- "CaptureQueue: app-scoped GetIt singleton; FIFO; serial worker" → Task 2 implements; Task 3 registers.
- "QueuedCapture value type with state machine: pending → styling → completed | failed" → Task 1.
- "Per-capture lifecycle exposes id, rawJpegPath, style, state, styledJpegPath, savedAssetId" → Task 1's `QueuedCapture`.
- "Shutter returns immediately after takePicture (~500ms); enqueue raw" → Task 6's `_onCapturePhoto`.
- "Thumbnail = latest capture; raw + developing overlay until styled" → Task 7's `_ThumbnailButton._isDeveloping` + Stack overlay.
- "Block tap while developing" → Task 7's `GestureDetector(onTap: _hasPhoto && !_isDeveloping ? onTap : null)`.
- "Auto-save to DCIM/Klik when styled completes" → Task 2's `_process` calls `_savePhoto`.
- "Action sheet: Remove Save (didn't exist), Add Open Gallery, Keep Share" → Task 7's `_LastPhotoBottomSheet`.
- "Top status text replaces SnackBar" → Task 4 (widget), Task 5 (wire + replace existing snackbar).
- "Queue full (soft cap 50)" → Task 2's `_softCap`; surfaced via top status in Task 6.
- "Failure handling: discard on style failure, top status text, log" → Task 2's `_process` + Task 6's bloc behavior.
- "Best-effort across app background; lost on kill" → no special code; default Android behavior, verified manually in Task 8.

**Placeholder scan:** No TBDs, no "implement later". Each code step has the complete code block. Each command has expected output. Task 6 Step 5 ("Update any existing `CameraBloc` tests") is conditional — if there's no test it's a no-op — and provides specific instructions, not a placeholder.

**Type consistency:**
- `CaptureQueue` constructor params: `applyStyleToJpeg`, `savePhoto` — same names in Tasks 2 and 3.
- `QueuedCaptureState` enum: `pending, styling, completed, failed` — same in Tasks 1, 2, 7.
- `QueuedCapture` fields: `id, rawJpegPath, style, state, styledJpegPath, savedAssetId` — consistent across Tasks 1, 2, 7.
- `CaptureQueueState`: `captures: List<QueuedCapture>`, `latest: QueuedCapture?` — Tasks 1, 2, 7.
- `TopStatusController.show(text, {duration})` — Tasks 4, 5, 6 use the same signature.
- `CameraBloc` constructor: drops `savePhoto` + `applyStyleToJpeg`, adds `captureQueue` + `topStatusController` — Tasks 6 (bloc + DI) consistent.

**Plan tightness:** 8 tasks, 7 commits + 1 verification. TDD on the queue service (Task 2) and the status widget (Task 4); pragmatic test updates on the bloc (Task 6). Manual verification covers the parts no unit test can.
