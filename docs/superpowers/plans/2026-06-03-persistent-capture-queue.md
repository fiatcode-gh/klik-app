# Persistent Capture Queue Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the capture pipeline durable across process death. In-flight captures survive OS kills (swipe-away, OOM) by persisting to a JSON manifest under `getApplicationSupportDirectory()`; on next launch the queue rehydrates and resumes processing. Re-saves use a deterministic filename so recovery never creates duplicate files in DCIM.

**Architecture:** A new `PendingCapturesStore` (data layer) owns serialization of in-flight captures to `pending_captures.json`. `CaptureQueue` calls the store on enqueue and on terminal transitions. A boot-time `recoverPendingCaptures()` reads the manifest and re-enqueues each entry into the queue; the existing `_drainLoop` picks them up and runs the existing `pending → styling → completed` pipeline. `SavePhoto` gains an optional `filename` parameter so the queue can pass a deterministic name derived from the raw JPEG path; on re-save, the same MediaStore row is overwritten, never duplicated.

**Tech Stack:** Flutter (existing), `dart:io` + `dart:convert` for file I/O (built-in), `package:path` for `basename` (existing), `package:path_provider` for app-support dir (existing), `Equatable` for value types (existing), `mocktail` + `flutter_test` for tests (existing).

**Spec:** `docs/superpowers/specs/2026-06-03-persistent-capture-queue-design.md`

---

## File structure

**New files:**

- `lib/features/capture_queue/domain/entities/pending_capture_entry.dart` — value type for a single persisted capture entry (id, rawJpegPath, style).
- `lib/features/capture_queue/data/stores/pending_captures_store.dart` — file-based JSON store: `read()` + `write()`. Fail-open on corrupt/missing/wrong-version. Atomic write via `.tmp` + `rename`. Serialized through a `_pendingWrite` chain.
- `lib/features/capture_queue/recover_pending_captures.dart` — top-level boot function: reads the manifest, re-enqueues each entry into `CaptureQueue`.
- `test/features/capture_queue/domain/entities/pending_capture_entry_test.dart` — value type tests.
- `test/features/capture_queue/data/stores/pending_captures_store_test.dart` — round-trip + edge case tests against a real temp file.
- `test/features/capture_queue/recover_pending_captures_test.dart` — orchestration tests with stubbed store and queue.
- `test/features/gallery/data/datasources/gallery_local_data_source_test.dart` — new: cover `savePhoto` with/without `filename`.
- `test/features/gallery/domain/usecases/save_photo_test.dart` — new: cover `filename` pass-through.

**Modified files:**

- `lib/features/capture_queue/domain/services/capture_queue.dart` — accept `PendingCapturesStore` in constructor; write on enqueue and on terminal transition; pass deterministic filename to `_savePhoto`.
- `lib/features/gallery/domain/usecases/save_photo.dart` — add optional `filename` parameter.
- `lib/features/gallery/data/datasources/gallery_local_data_source.dart` — `savePhoto` accepts optional `filename`; uses it as MediaStore title.
- `lib/core/di/injection_container.dart` — register `PendingCapturesStore` singleton.
- `lib/main.dart` — call `recoverPendingCaptures()` after `initDependencies()`.
- `test/features/capture_queue/domain/services/capture_queue_test.dart` — mock the store, cover new write sites and the deterministic filename in the save call.

---

## Task 1: `PendingCaptureEntry` value type

**Files:**
- Create: `lib/features/capture_queue/domain/entities/pending_capture_entry.dart`
- Test: `test/features/capture_queue/domain/entities/pending_capture_entry_test.dart`

**Rationale:** Pure value type — the persisted shape. Distinct from `QueuedCapture` because the persisted shape is a strict subset (no transient paths, no state). Pinning it down first lets later tasks reference concrete types.

- [ ] **Step 1: Write the failing test for `PendingCaptureEntry`**

Create `test/features/capture_queue/domain/entities/pending_capture_entry_test.dart`:

```dart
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/capture_queue/domain/entities/pending_capture_entry_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart'`

- [ ] **Step 3: Write minimal implementation**

Create `lib/features/capture_queue/domain/entities/pending_capture_entry.dart`:

```dart
import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class PendingCaptureEntry extends Equatable {
  final String id;
  final String rawJpegPath;
  final CameraStyle? style;

  const PendingCaptureEntry({
    required this.id,
    required this.rawJpegPath,
    required this.style,
  });

  PendingCaptureEntry copyWith({
    String? id,
    String? rawJpegPath,
    CameraStyle? style,
  }) {
    return PendingCaptureEntry(
      id: id ?? this.id,
      rawJpegPath: rawJpegPath ?? this.rawJpegPath,
      style: style ?? this.style,
    );
  }

  @override
  List<Object?> get props => [id, rawJpegPath, style];
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/features/capture_queue/domain/entities/pending_capture_entry_test.dart`
Expected: PASS — all 4 tests green

- [ ] **Step 5: Commit**

```bash
git add lib/features/capture_queue/domain/entities/pending_capture_entry.dart test/features/capture_queue/domain/entities/pending_capture_entry_test.dart
git commit -m "feat(capture_queue): add PendingCaptureEntry value type"
```

---

## Task 2: `PendingCapturesStore` — read behavior

**Files:**
- Create: `lib/features/capture_queue/data/stores/pending_captures_store.dart`
- Test: `test/features/capture_queue/data/stores/pending_captures_store_test.dart`

**Rationale:** The store's read path is the most behaviorally complex (fail-open on missing/corrupt/wrong-version, drop entries with missing files). Implement it first, write in Task 3.

- [ ] **Step 1: Write the failing tests for `read()`**

Create `test/features/capture_queue/data/stores/pending_captures_store_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';

class _MockPathProvider extends PathProviderPlatform {
  final String appSupportDir;
  _MockPathProvider(this.appSupportDir);
  @override
  Future<String?> getApplicationSupportPath() async => appSupportDir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory appSupportDir;
  late PendingCapturesStore store;

  setUp(() async {
    appSupportDir = await Directory.systemTemp.createTemp('pending_store_test');
    PathProviderPlatform.instance = _MockPathProvider(appSupportDir.path);
    store = PendingCapturesStore();
  });

  tearDown(() async {
    await appSupportDir.delete(recursive: true);
  });

  test('read on missing file returns empty list', () async {
    final result = await store.read();
    expect(result, isEmpty);
  });

  test('read on corrupt JSON moves file aside and returns empty list',
      () async {
    final manifest = File('${appSupportDir.path}/pending_captures.json');
    await manifest.writeAsString('not valid json{{{');

    final result = await store.read();
    expect(result, isEmpty);

    final moved = appSupportDir
        .listSync()
        .where((e) => e.path.contains('pending_captures.json.corrupt-'))
        .toList();
    expect(moved, hasLength(1));
  });

  test('read on version mismatch moves file aside and returns empty list',
      () async {
    final manifest = File('${appSupportDir.path}/pending_captures.json');
    await manifest.writeAsString(jsonEncode({'version': 99, 'captures': []}));

    final result = await store.read();
    expect(result, isEmpty);
  });

  test('read returns entries with non-existent rawJpegPath dropped', () async {
    final manifest = File('${appSupportDir.path}/pending_captures.json');
    final existingFile = File('${appSupportDir.path}/CAP1.jpg');
    await existingFile.writeAsBytes([0]);
    await manifest.writeAsString(jsonEncode({
      'version': 1,
      'captures': [
        {'id': 'a', 'rawJpegPath': existingFile.path, 'style': 's1_01'},
        {'id': 'b', 'rawJpegPath': '/nonexistent/CAP2.jpg', 'style': null},
      ],
    }));

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single.id, 'a');
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/capture_queue/data/stores/pending_captures_store_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart'`

- [ ] **Step 3: Write minimal implementation (read path only)**

Create `lib/features/capture_queue/data/stores/pending_captures_store.dart`:

```dart
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';

class PendingCapturesStore {
  static const int _currentVersion = 1;
  static const String _fileName = 'pending_captures.json';

  Future<File> _resolveFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }

  Future<List<PendingCaptureEntry>> read() async {
    final file = await _resolveFile();
    if (!await file.exists()) return [];

    final Map<String, dynamic> envelope;
    try {
      final raw = await file.readAsString();
      envelope = jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      developer.log(
        'PendingCapturesStore: corrupt manifest, moving aside: $e',
        name: 'klik.capture_queue',
      );
      await _moveAside(file);
      return [];
    }

    if (envelope['version'] != _currentVersion) {
      developer.log(
        'PendingCapturesStore: version mismatch (${envelope['version']}), moving aside',
        name: 'klik.capture_queue',
      );
      await _moveAside(file);
      return [];
    }

    final List<dynamic> rawCaptures =
        (envelope['captures'] as List<dynamic>?) ?? const [];
    final entries = <PendingCaptureEntry>[];
    for (final raw in rawCaptures) {
      try {
        final map = raw as Map<String, dynamic>;
        final id = map['id'] as String;
        final rawJpegPath = map['rawJpegPath'] as String;
        final styleName = map['style'] as String?;
        final style = styleName == null ? null : _parseStyle(styleName);
        if (styleName != null && style == null) continue;

        if (!await File(rawJpegPath).exists()) {
          developer.log(
            'PendingCapturesStore: dropping $id, raw file gone: $rawJpegPath',
            name: 'klik.capture_queue',
          );
          continue;
        }

        entries.add(PendingCaptureEntry(
          id: id,
          rawJpegPath: rawJpegPath,
          style: style,
        ));
      } catch (e) {
        developer.log(
          'PendingCapturesStore: skipping malformed entry: $e',
          name: 'klik.capture_queue',
        );
      }
    }
    return entries;
  }

  CameraStyle? _parseStyle(String name) {
    for (final s in CameraStyle.values) {
      if (s.name == name) return s;
    }
    return null;
  }

  Future<void> _moveAside(File file) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final moved = File('${file.path}.corrupt-$ts');
    try {
      await file.rename(moved.path);
    } catch (_) {
      // best-effort; the next write() will overwrite the original path
    }
  }
}
```

Note: `write()` is added in Task 3. For now the class is incomplete (no `write` method), but the test for `read` will pass.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/features/capture_queue/data/stores/pending_captures_store_test.dart`
Expected: PASS — all 4 read tests green

- [ ] **Step 5: Commit**

```bash
git add lib/features/capture_queue/data/stores/pending_captures_store.dart test/features/capture_queue/data/stores/pending_captures_store_test.dart
git commit -m "feat(capture_queue): PendingCapturesStore read path with fail-open semantics"
```

---

## Task 3: `PendingCapturesStore` — write behavior

**Files:**
- Modify: `lib/features/capture_queue/data/stores/pending_captures_store.dart`
- Modify: `test/features/capture_queue/data/stores/pending_captures_store_test.dart`

- [ ] **Step 1: Write the failing tests for `write()`**

Append to `test/features/capture_queue/data/stores/pending_captures_store_test.dart` (inside the `main` function, after the existing tests):

```dart
  test('write then read round-trips a single entry', () async {
    final entry = PendingCaptureEntry(
      id: 'cap-7',
      rawJpegPath: '${appSupportDir.path}/CAP123.jpg',
      style: null,
    );
    await File(entry.rawJpegPath).writeAsBytes([0]);
    await store.write([entry]);

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single, equals(entry));
  });

  test('write then read preserves multiple entries in order', () async {
    final entries = [
      PendingCaptureEntry(
        id: 'cap-1',
        rawJpegPath: '${appSupportDir.path}/CAP1.jpg',
        style: null,
      ),
      PendingCaptureEntry(
        id: 'cap-2',
        rawJpegPath: '${appSupportDir.path}/CAP2.jpg',
        style: CameraStyle.s1_01,
      ),
      PendingCaptureEntry(
        id: 'cap-3',
        rawJpegPath: '${appSupportDir.path}/CAP3.jpg',
        style: null,
      ),
    ];
    for (final e in entries) {
      await File(e.rawJpegPath).writeAsBytes([0]);
    }
    await store.write(entries);

    final result = await store.read();
    expect(result, hasLength(3));
    expect(result[0].id, 'cap-1');
    expect(result[1].id, 'cap-2');
    expect(result[1].style, CameraStyle.s1_01);
    expect(result[2].id, 'cap-3');
  });

  test('serialized JSON has version 1 envelope', () async {
    await store.write([]);

    final manifest = File('${appSupportDir.path}/pending_captures.json');
    final raw = await manifest.readAsString();
    final envelope = jsonDecode(raw) as Map<String, dynamic>;
    expect(envelope['version'], 1);
    expect(envelope['captures'], isEmpty);
  });

  test('concurrent writes are serialized; final content matches the last call',
      () async {
    final entryA = PendingCaptureEntry(
      id: 'cap-a',
      rawJpegPath: '${appSupportDir.path}/CAP_A.jpg',
      style: null,
    );
    final entryB = PendingCaptureEntry(
      id: 'cap-b',
      rawJpegPath: '${appSupportDir.path}/CAP_B.jpg',
      style: null,
    );
    await File(entryA.rawJpegPath).writeAsBytes([0]);
    await File(entryB.rawJpegPath).writeAsBytes([0]);

    final f1 = store.write([entryA]);
    final f2 = store.write([entryB]);
    await Future.wait([f1, f2]);

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single.id, 'cap-b');
  });

  test('write overwrites a stale .tmp file from a previous crashed write',
      () async {
    final tmpPath = '${appSupportDir.path}/pending_captures.json.tmp';
    await File(tmpPath).writeAsString('stale partial content');

    final entry = PendingCaptureEntry(
      id: 'cap-1',
      rawJpegPath: '${appSupportDir.path}/CAP1.jpg',
      style: null,
    );
    await File(entry.rawJpegPath).writeAsBytes([0]);
    await store.write([entry]);

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single.id, 'cap-1');
  });
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/capture_queue/data/stores/pending_captures_store_test.dart`
Expected: FAIL — `Class 'PendingCapturesStore' has no instance method 'write'`

- [ ] **Step 3: Implement `write()` with atomic rename + serialization chain**

Edit `lib/features/capture_queue/data/stores/pending_captures_store.dart`. Add a private field after the class opens and a new `write` method.

Replace the class body (everything from `class PendingCapturesStore {` through the closing `}`) with:

```dart
class PendingCapturesStore {
  static const int _currentVersion = 1;
  static const String _fileName = 'pending_captures.json';

  Future<void>? _pendingWrite;

  Future<File> _resolveFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }

  Future<List<PendingCaptureEntry>> read() async {
    // ... keep existing read() implementation ...
  }

  Future<void> write(List<PendingCaptureEntry> entries) async {
    final previous = _pendingWrite ?? Future<void>.value();
    final completer = Completer<void>();
    _pendingWrite = completer.future;
    try {
      await previous;
      final file = await _resolveFile();
      final envelope = {
        'version': _currentVersion,
        'captures': entries
            .map(
              (e) => {
                'id': e.id,
                'rawJpegPath': e.rawJpegPath,
                'style': e.style?.name,
              },
            )
            .toList(),
      };
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(envelope));
      await tmp.rename(file.path);
    } finally {
      completer.complete();
    }
  }

  // ... keep existing _parseStyle and _moveAside helpers ...
}
```

Add the import for `Completer` at the top of the file:

```dart
import 'dart:async';
```

(alongside the existing `dart:convert`, `dart:developer`, `dart:io`, etc.)

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/features/capture_queue/data/stores/pending_captures_store_test.dart`
Expected: PASS — all 9 tests green

- [ ] **Step 5: Commit**

```bash
git add lib/features/capture_queue/data/stores/pending_captures_store.dart test/features/capture_queue/data/stores/pending_captures_store_test.dart
git commit -m "feat(capture_queue): PendingCapturesStore atomic write with serialized chain"
```

---

## Task 4: `SavePhoto` use case — optional `filename` parameter

**Files:**
- Modify: `lib/features/gallery/domain/usecases/save_photo.dart`
- Create: `test/features/gallery/domain/usecases/save_photo_test.dart`

**Rationale:** The use case must pass an optional `filename` to the repository. Other use cases (share, copy) are unaffected — they don't pass `filename` and get the existing timestamp-based naming. The capture queue caller will pass a deterministic name derived from the raw JPEG path.

- [ ] **Step 1: Write the failing test**

Create `test/features/gallery/domain/usecases/save_photo_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:mocktail/mocktail.dart';

class _MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late _MockGalleryRepository repo;
  late SavePhoto usecase;

  setUp(() {
    repo = _MockGalleryRepository();
    usecase = SavePhoto(repo);
  });

  test('forwards filename to repository.savePhoto when provided', () async {
    when(
      () => repo.savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/Klik_CAP123.jpg'));

    final result = await usecase('/src/path.jpg', filename: 'Klik_CAP123.jpg');

    expect(result.isRight(), isTrue);
    verify(() => repo.savePhoto('/src/path.jpg', filename: 'Klik_CAP123.jpg'))
        .called(1);
  });

  test('omits filename when not provided (share/copy callers)', () async {
    when(
      () => repo.savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/Klik_ts.jpg'));

    final result = await usecase('/src/path.jpg');

    expect(result.isRight(), isTrue);
    verify(() => repo.savePhoto('/src/path.jpg', filename: null)).called(1);
  });

  test('forwards repository failure', () async {
    when(
      () => repo.savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => left(StorageFailure(message: 'boom')));

    final result = await usecase('/src/path.jpg', filename: 'Klik_CAP1.jpg');

    expect(result.isLeft(), isTrue);
    result.fold(
      (f) => expect(f, isA<StorageFailure>()),
      (_) => fail('expected left'),
    );
  });
}
```

- [ ] **Step 2: Run test to verify it fails to compile**

Run: `flutter test test/features/gallery/domain/usecases/save_photo_test.dart`
Expected: COMPILE ERROR — `The named parameter 'filename' isn't defined for 'SavePhoto.call'`

- [ ] **Step 3: Add the optional `filename` parameter**

Replace `lib/features/gallery/domain/usecases/save_photo.dart` with:

```dart
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';

class SavePhoto {
  final GalleryRepository repository;

  SavePhoto(this.repository);

  Future<Either<Failure, String>> call(
    String sourcePath, {
    String? filename,
  }) {
    return repository.savePhoto(sourcePath, filename: filename);
  }
}
```

- [ ] **Step 4: Run test to verify it still fails to compile (repository change pending)**

Run: `flutter test test/features/gallery/domain/usecases/save_photo_test.dart`
Expected: COMPILE ERROR — `The named parameter 'filename' isn't defined for 'GalleryRepository'`

This is expected — the repository interface doesn't have `filename` yet. Task 5 adds it. Continue.

- [ ] **Step 5: Commit the use case change**

```bash
git add lib/features/gallery/domain/usecases/save_photo.dart
git commit -m "feat(gallery): optional filename parameter on SavePhoto use case"
```

---

## Task 5: `GalleryRepository` interface + `GalleryLocalDataSource` — accept `filename`

**Files:**
- Modify: `lib/features/gallery/domain/repositories/gallery_repository.dart`
- Modify: `lib/features/gallery/data/repositories/gallery_repository_impl.dart`
- Modify: `lib/features/gallery/data/datasources/gallery_local_data_source.dart`
- Create: `test/features/gallery/data/datasources/gallery_local_data_source_test.dart`
- Test: `test/features/gallery/domain/usecases/save_photo_test.dart` (already exists from Task 4; re-run to confirm it passes)

**Testability note:** The `savePhoto` integration path goes through `PhotoManager.requestPermissionExtend()` and `PhotoManager.editor.saveImageWithPath()` — both are static-like APIs that are awkward to mock without complex zone overrides. We extract the pure filename-resolution logic into a `@visibleForTesting` static method (`resolveFileName`) so the contract is testable in isolation. The end-to-end MediaStore call is covered by the manual integration gate in Task 9.

- [ ] **Step 1: Update the repository interface**

In `lib/features/gallery/domain/repositories/gallery_repository.dart`, change the `savePhoto` signature to:

```dart
Future<Either<Failure, String>> savePhoto(
  String sourcePath, {
  String? filename,
});
```

- [ ] **Step 2: Update the repository implementation**

In `lib/features/gallery/data/repositories/gallery_repository_impl.dart`, change the `savePhoto` method to forward `filename`:

```dart
@override
Future<Either<Failure, String>> savePhoto(
  String sourcePath, {
  String? filename,
}) {
  return localDataSource.savePhoto(sourcePath, filename: filename);
}
```

- [ ] **Step 3: Write the failing test for `resolveFileName`**

Create `test/features/gallery/data/datasources/gallery_local_data_source_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';

void main() {
  group('GalleryLocalDataSource.resolveFileName', () {
    test('returns provided filename as-is when not null', () {
      expect(
        GalleryLocalDataSource.resolveFileName(filename: 'Klik_CAP123.jpg'),
        'Klik_CAP123.jpg',
      );
    });

    test('returns timestamp-based name when filename is null', () {
      final ts = DateTime(2026, 1, 1, 12, 0, 0);
      final result = GalleryLocalDataSource.resolveFileName(now: ts);
      expect(result, startsWith('Klik_'));
      expect(result, endsWith('.jpg'));
      expect(result, contains('2026'));
    });

    test('null filename with null now uses system clock', () {
      final result = GalleryLocalDataSource.resolveFileName();
      expect(result, matches(RegExp(r'^Klik_.+\.jpg$')));
    });
  });
}
```

- [ ] **Step 4: Run test to verify it fails**

Run: `flutter test test/features/gallery/data/datasources/gallery_local_data_source_test.dart`
Expected: FAIL — `'GalleryLocalDataSource.resolveFileName' isn't defined`

- [ ] **Step 5: Add the static helper to `GalleryLocalDataSource` and use it in `savePhoto`**

Edit `lib/features/gallery/data/datasources/gallery_local_data_source.dart`.

Add the import at the top of the file:

```dart
import 'package:flutter/foundation.dart' show visibleForTesting;
```

Add the static method inside the class (anywhere — let's put it near the bottom, before the existing private helpers):

```dart
@visibleForTesting
static String resolveFileName({String? filename, DateTime? now}) {
  if (filename != null) return filename;
  final ts = (now ?? DateTime.now())
      .toIso8601String()
      .replaceAll(':', '-')
      .replaceAll('.', '-');
  return '${AppConstants.photoFilePrefix}_$ts.jpg';
}
```

Replace the `savePhoto` method (lines 103-131) with:

```dart
Future<Either<Failure, String>> savePhoto(
  String sourcePath, {
  String? filename,
}) async {
  try {
    final PermissionState ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) {
      return left(PermissionFailure(message: 'Storage permission denied'));
    }

    final fileName = resolveFileName(filename: filename);

    final AssetEntity? entity = await PhotoManager.editor.saveImageWithPath(
      sourcePath,
      title: fileName,
      relativePath: 'DCIM/${AppConstants.albumName}',
    );

    if (entity == null) {
      return left(StorageFailure(message: 'Failed to save photo'));
    }

    final file = await entity.file;
    return right(file?.path ?? '');
  } catch (e) {
    return left(StorageFailure(message: e.toString()));
  }
}
```

- [ ] **Step 6: Run tests to verify all green**

Run: `flutter test test/features/gallery/data/datasources/gallery_local_data_source_test.dart test/features/gallery/domain/usecases/save_photo_test.dart`
Expected: PASS — both files green

- [ ] **Step 7: Commit**

```bash
git add lib/features/gallery/domain/repositories/gallery_repository.dart lib/features/gallery/data/repositories/gallery_repository_impl.dart lib/features/gallery/data/datasources/gallery_local_data_source.dart test/features/gallery/data/datasources/gallery_local_data_source_test.dart
git commit -m "feat(gallery): savePhoto accepts optional filename for deterministic naming"
```

---

## Task 6: `CaptureQueue` integration — store dep, write sites, deterministic filename

**Files:**
- Modify: `lib/features/capture_queue/domain/services/capture_queue.dart`
- Modify: `test/features/capture_queue/domain/services/capture_queue_test.dart`

**Rationale:** `CaptureQueue` is the central integration point. Three changes: accept `PendingCapturesStore` in the constructor; write on enqueue and on terminal transition; pass a deterministic filename to `_savePhoto` so re-saves overwrite the same MediaStore row.

**Test design note:** `mocktail`'s `verify().callCount` consumes the verified call, so we cannot safely call `verify` twice in the same test to count across a phase boundary. Instead, we record every `write` call into a `List<List<PendingCaptureEntry>>` via the mock's `thenAnswer`, and assert on the list directly. This is more reliable and reads as a side-effect-style test, matching the project's existing patterns.

- [ ] **Step 1: Update existing test stubs to include the new `filename` named parameter**

The existing tests stub `savePhoto(any())`. After Task 4-5, `SavePhoto.call` has a named `filename` parameter — mocktail requires explicit stubbing for named parameters or the call will fail with a `MissingStubError`.

In `test/features/capture_queue/domain/services/capture_queue_test.dart`, find every stub of `savePhoto` and update it. The existing pattern (e.g. lines 57-59) is:

```dart
when(
  () => savePhoto(any()),
).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));
```

Replace each one with:

```dart
when(
  () => savePhoto(any(), filename: any(named: 'filename')),
).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));
```

Use `sed` or your editor's find/replace — there are multiple call sites in the file. Verify by re-running the existing test suite after the change (it should still pass).

- [ ] **Step 2: Add a mock for `PendingCapturesStore` and a side-effect list**

At the top of `test/features/capture_queue/domain/services/capture_queue_test.dart`, add (alongside the other `_Mock*` classes):

```dart
class _MockPendingCapturesStore extends Mock implements PendingCapturesStore {}
```

Add the new imports:

```dart
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';
```

- [ ] **Step 3: Wire the mock into the test `setUp` with a side-effect list**

In the `setUp` lambda (currently around lines 26-35), add the new mock, the write-call list, and pass the mock to the constructor:

```dart
late _MockPendingCapturesStore pendingCapturesStore;
late List<List<PendingCaptureEntry>> writeCalls;

setUp(() {
  applyStyle = _MockApplyStyleToJpeg();
  savePhoto = _MockSavePhoto();
  topStatusController = _MockTopStatusController();
  pendingCapturesStore = _MockPendingCapturesStore();
  writeCalls = <List<PendingCaptureEntry>>[];
  when(() => pendingCapturesStore.write(any())).thenAnswer((inv) async {
    final args = inv.positionalArguments;
    if (args.isNotEmpty && args.first is List<PendingCaptureEntry>) {
      writeCalls.add(List<PendingCaptureEntry>.from(
        args.first as List<PendingCaptureEntry>,
      ));
    }
  });
  queue = CaptureQueue(
    applyStyleToJpeg: applyStyle,
    savePhoto: savePhoto,
    topStatusController: topStatusController,
    pendingCapturesStore: pendingCapturesStore,
  );
});
```

Add the field declarations alongside the other `late` fields (top of `main`):

```dart
late _MockPendingCapturesStore pendingCapturesStore;
late List<List<PendingCaptureEntry>> writeCalls;
```

- [ ] **Step 4: Write the failing tests for the new behavior**

Append to `test/features/capture_queue/domain/services/capture_queue_test.dart` (inside `main`, after the existing tests):

```dart
  group('persistent manifest', () {
    test('enqueue writes the new in-flight capture to the store', () async {
      queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
      await pumpUntil(() => writeCalls.isNotEmpty);
      expect(writeCalls, hasLength(1));
      expect(writeCalls.first, hasLength(1));
      expect(writeCalls.first.single.id, startsWith('cap-'));
      expect(writeCalls.first.single.rawJpegPath, '/tmp/CAP123.jpg');
      expect(writeCalls.first.single.style, CameraStyle.s1_01);
    });

    test('pending → styling transition does NOT trigger a write', () async {
      // Slow the style future so we can observe the styling state.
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

      // Resolve styling. The terminal write will fire.
      styleGate.complete(right('/tmp/styled.jpg'));
      await pumpUntil(
        () => queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );

      // Exactly one additional write (the terminal one), not two.
      expect(writeCalls.length - writesAfterEnqueue, 1);
    });

    test('terminal completed write has zero in-flight entries', () async {
      queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
      await pumpUntil(
        () => queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );
      // writeCalls: [enqueue-with-1-entry, terminal-with-0-entries]
      expect(writeCalls, hasLength(2));
      expect(writeCalls.last, isEmpty);
    });

    test('terminal failed (style error) write has zero in-flight entries',
        () async {
      when(
        () => applyStyle(
          jpegPath: any(named: 'jpegPath'),
          style: any(named: 'style'),
        ),
      ).thenAnswer((_) async => left(StorageFailure(message: 'boom')));

      queue.enqueue(rawJpegPath: '/tmp/CAP123.jpg', style: CameraStyle.s1_01);
      await pumpUntil(
        () => queue.listenable.value.captures.first.state ==
            QueuedCaptureState.failed,
      );

      expect(writeCalls, hasLength(2));
      expect(writeCalls.last, isEmpty);
    });

    test('save call uses deterministic filename from rawJpegPath', () async {
      queue.enqueue(
        rawJpegPath: '/data/cache/CAP1735123456789.jpg',
        style: CameraStyle.s1_01,
      );
      await pumpUntil(
        () => queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );

      verify(
        () => savePhoto(
          any(),
          filename: 'Klik_CAP1735123456789',
        ),
      ).called(1);
    });

    test('store is not called for transient UI updates', () async {
      queue.enqueue(rawJpegPath: '/tmp/CAP1.jpg', style: CameraStyle.s1_01);
      await pumpUntil(
        () => queue.listenable.value.captures.first.state ==
            QueuedCaptureState.completed,
      );
      // Exactly two writes: enqueue + terminal.
      expect(writeCalls, hasLength(2));
    });
  });
```

- [ ] **Step 5: Run tests to verify they fail**

Run: `flutter test test/features/capture_queue/domain/services/capture_queue_test.dart`
Expected: FAIL — `'pendingCapturesStore' isn't defined for CaptureQueue` / constructor argument mismatch

- [ ] **Step 6: Add the `PendingCapturesStore` dep and write call sites to `CaptureQueue`**

Edit `lib/features/capture_queue/domain/services/capture_queue.dart`. Add the imports:

```dart
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';
import 'package:path/path.dart' as p;
```

Modify the constructor to add the new field and initialize it. Replace the existing constructor block:

```dart
class CaptureQueue {
  static const int _softCap = 50;

  final ApplyStyleToJpeg _applyStyleToJpeg;
  final SavePhoto _savePhoto;
  final TopStatusController _topStatusController;
  final PendingCapturesStore _pendingCapturesStore;

  final ValueNotifier<CaptureQueueState> _state = ValueNotifier(
    const CaptureQueueState.empty(),
  );

  bool _draining = false;
  int _nextIdCounter = 0;

  CaptureQueue({
    required ApplyStyleToJpeg applyStyleToJpeg,
    required SavePhoto savePhoto,
    required TopStatusController topStatusController,
    required PendingCapturesStore pendingCapturesStore,
  }) : _applyStyleToJpeg = applyStyleToJpeg,
       _savePhoto = savePhoto,
       _topStatusController = topStatusController,
       _pendingCapturesStore = pendingCapturesStore;
```

In `enqueue`, after the existing `_updateDevelopingStatus();` (line 63) and before the existing `unawaited(_drainLoop());` (line 64), add a single line:

```dart
    _persistInFlight();
```

Replace the entire `_process` method with the version below (the only behavioral changes are: deterministic filename in the save call, and `_persistInFlight()` after each terminal transition):

```dart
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
      _topStatusController.show("Couldn't apply style");
      _transition(capture.id, state: QueuedCaptureState.failed);
      _persistInFlight();
      return;
    }

    final stem = p.basename(capture.rawJpegPath)
        .replaceAll(RegExp(r'\.[^.]+$'), '');
    final filename = 'Klik_$stem';
    final saveResult = await _savePhoto(styledPath, filename: filename);
    final filePath = saveResult.fold((_) => null, (p) => p);
    if (filePath == null) {
      developer.log(
        'CaptureQueue: save failed for ${capture.id}',
        name: 'klik.capture_queue',
      );
      _topStatusController.show("Couldn't save photo");
      _transition(
        capture.id,
        state: QueuedCaptureState.failed,
        styledJpegPath: styledPath,
      );
      _persistInFlight();
      return;
    }

    _transition(
      capture.id,
      state: QueuedCaptureState.completed,
      styledJpegPath: styledPath,
      savedFilePath: filePath,
    );
    _persistInFlight();
  }
```

Add the two private helpers at the end of the class (after `_updateDevelopingStatus`, before `dispose`):

```dart
  void _persistInFlight() {
    unawaited(_pendingCapturesStore.write(_serializeInFlight()));
  }

  List<PendingCaptureEntry> _serializeInFlight() {
    return _state.value.captures
        .where(
          (c) =>
              c.state == QueuedCaptureState.pending ||
              c.state == QueuedCaptureState.styling,
        )
        .map(
          (c) => PendingCaptureEntry(
            id: c.id,
            rawJpegPath: c.rawJpegPath,
            style: c.style,
          ),
        )
        .toList();
  }
```

- [ ] **Step 7: Run test to verify it passes**

Run: `flutter test test/features/capture_queue/domain/services/capture_queue_test.dart`
Expected: PASS — all tests green (existing + new)

- [ ] **Step 8: Commit**

```bash
git add lib/features/capture_queue/domain/services/capture_queue.dart test/features/capture_queue/domain/services/capture_queue_test.dart
git commit -m "feat(capture_queue): persist in-flight to PendingCapturesStore; deterministic save filename"
```

---

## Task 7: `recoverPendingCaptures()` orchestration

**Files:**
- Create: `lib/features/capture_queue/recover_pending_captures.dart`
- Create: `test/features/capture_queue/recover_pending_captures_test.dart`

**Rationale:** Top-level function called from `main.dart` after `initDependencies`. Reads the manifest and re-enqueues each entry. The testable surface is the function's interaction with the store and queue.

- [ ] **Step 1: Write the failing test**

Create `test/features/capture_queue/recover_pending_captures_test.dart`:

```dart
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
    if (sl.isRegistered<PendingCapturesStore>()) sl.unregister<PendingCapturesStore>();
    if (sl.isRegistered<CaptureQueue>()) sl.unregister<CaptureQueue>();
    store = _MockPendingCapturesStore();
    queue = _MockCaptureQueue();
    sl.registerSingleton<PendingCapturesStore>(store);
    sl.registerSingleton<CaptureQueue>(queue);
    when(() => queue.enqueue(
          rawJpegPath: any(named: 'rawJpegPath'),
          style: any(named: 'style'),
        )).thenReturn('cap-x');
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  test('re-enqueues every entry from the manifest', () async {
    when(() => store.read()).thenAnswer((_) async => [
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
        ]);

    await recoverPendingCaptures();

    verify(() => queue.enqueue(
          rawJpegPath: '/p/CAP1.jpg',
          style: CameraStyle.s1_01,
        )).called(1);
    verify(() => queue.enqueue(
          rawJpegPath: '/p/CAP2.jpg',
          style: null,
        )).called(1);
    verify(() => queue.enqueue(
          rawJpegPath: '/p/CAP3.jpg',
          style: CameraStyle.s2_01,
        )).called(1);
  });

  test('empty manifest results in zero enqueues', () async {
    when(() => store.read()).thenAnswer((_) async => []);

    await recoverPendingCaptures();

    verifyNever(() => queue.enqueue(
          rawJpegPath: any(named: 'rawJpegPath'),
          style: any(named: 'style'),
        ));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/capture_queue/recover_pending_captures_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:klik/features/capture_queue/recover_pending_captures.dart'`

- [ ] **Step 3: Write the orchestration function**

Create `lib/features/capture_queue/recover_pending_captures.dart`:

```dart
import 'package:get_it/get_it.dart';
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/features/capture_queue/recover_pending_captures_test.dart`
Expected: PASS — both tests green

- [ ] **Step 5: Commit**

```bash
git add lib/features/capture_queue/recover_pending_captures.dart test/features/capture_queue/recover_pending_captures_test.dart
git commit -m "feat(capture_queue): recoverPendingCaptures boot orchestration"
```

---

## Task 8: DI registration + `main.dart` wiring

**Files:**
- Modify: `lib/core/di/injection_container.dart`
- Modify: `lib/main.dart`

**Rationale:** Wire the new `PendingCapturesStore` into DI and call `recoverPendingCaptures()` after `initDependencies`. No domain logic — just plumbing.

- [ ] **Step 1: Register `PendingCapturesStore` in DI**

Edit `lib/core/di/injection_container.dart`. Add the import:

```dart
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
```

Inside the `initDependencies` function, after the existing `// === Capture Queue ===` block (line 98-105), add the new store registration *before* the `CaptureQueue` registration so the order is clear:

```dart
  // === Capture Queue ===
  sl.registerLazySingleton<PendingCapturesStore>(() => PendingCapturesStore());
  sl.registerLazySingleton<CaptureQueue>(
    () => CaptureQueue(
      applyStyleToJpeg: sl<ApplyStyleToJpeg>(),
      savePhoto: sl<SavePhoto>(),
      topStatusController: sl<TopStatusController>(),
      pendingCapturesStore: sl<PendingCapturesStore>(),
    ),
  );
```

- [ ] **Step 2: Update `main.dart` to call `recoverPendingCaptures`**

Replace `lib/main.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:klik/app.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/features/capture_queue/recover_pending_captures.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  await recoverPendingCaptures();
  runApp(const KlikApp());
}
```

- [ ] **Step 3: Run the full test suite to confirm no regressions**

Run: `flutter test`
Expected: all tests green (no new failures, no regressions)

- [ ] **Step 4: Run `flutter analyze` to catch any static issues**

Run: `flutter analyze`
Expected: 0 errors. Warnings about style may exist; address only those that block tests.

- [ ] **Step 5: Commit**

```bash
git add lib/core/di/injection_container.dart lib/main.dart
git commit -m "feat: wire PendingCapturesStore into DI and call recoverPendingCaptures on boot"
```

---

## Task 9: Manual verification gate

**Files:** none (manual / integration verification)

**Rationale:** The recovery flow involves real device-level process death, which unit tests can't exercise. Three manual scenarios cover the most likely failure modes and confirm the integration works end-to-end.

- [ ] **Step 1: Format, analyze, and test**

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

Expected: all green, no formatting drift.

- [ ] **Step 2: Run the app on a real device or emulator**

```bash
flutter run -d <device-id>
```

- [ ] **Step 3: Verify the happy recovery path**

1. Cold-launch the app. Grant the gallery permission prompt if it appears.
2. Capture 3 photos in rapid burst (don't wait for `Developing…` to clear).
3. Swipe the app away from recents *while* the status still shows `Developing 3 photos…` or `Developing 2 photos…`.
4. Relaunch the app.
5. Confirm: all 3 photos appear in `DCIM/Klik` with filenames matching `Klik_CAP{ts}.jpg`. No duplicates.

- [ ] **Step 4: Verify the styled recovery path**

1. Cold-launch. Set style to Velvia 50 (`S1 01`).
2. Capture 2 photos in burst. Swipe-kill during `Developing…`.
3. Relaunch. Confirm: 2 photos in DCIM/Klik; the styled output (warmer, more saturated) is what landed — not the raw.

- [ ] **Step 5: Verify the permission-revoked path**

1. Cold-launch. Capture 1 photo, let it complete (so the file is in DCIM and the manifest is empty).
2. `adb shell pm revoke <package> android.permission.READ_MEDIA_IMAGES` (or revoke via system Settings → Apps → Klik → Photos & videos → Don't allow).
3. Cold-launch. Capture 1 photo. Swipe-kill during `Developing…`.
4. Re-grant the permission. Relaunch the app.
5. Confirm: the recovery save proceeds (or fails cleanly with the existing toast if the user denies).

- [ ] **Step 6: Final commit if any formatting or analysis cleanup was needed**

```bash
git add -A
git commit -m "chore: post-implementation formatting and analysis cleanup"
```

Skip this step if no changes were made.

---

## Self-Review Checklist (run after plan is complete)

- [ ] **Spec coverage:**
  - Persistent manifest across kill → Tasks 2, 3, 6
  - Rehydrate on next launch → Task 7
  - Auto-resume worker → Task 7 (re-enqueue triggers existing `_drainLoop`)
  - Idempotent re-save (no duplicate) → Tasks 4, 5, 6 (filename param + deterministic name)
  - Fail-open on missing/corrupt/wrong-version → Task 2
  - Atomic write → Task 3
  - Drop entries with missing raw file → Task 2
  - Serialize concurrent writes → Task 3
  - DI registration → Task 8
  - Boot wiring → Task 8
  - Tests for store, recovery, queue integration, save → Tasks 2, 3, 4, 5, 6, 7
  - Manual gate → Task 9

- [ ] **Placeholder scan:** no TBDs, no "implement later", no "add appropriate error handling" without specific guidance.

- [ ] **Type consistency:**
  - `PendingCaptureEntry({id, rawJpegPath, style})` — consistent across Tasks 1, 2, 3, 6, 7.
  - `PendingCapturesStore.read()` / `.write(List<PendingCaptureEntry>)` — consistent across Tasks 2, 3, 6, 7.
  - `SavePhoto.call(String sourcePath, {String? filename})` — consistent across Tasks 4, 5, 6.
  - `GalleryLocalDataSource.savePhoto(String sourcePath, {String? filename})` — consistent across Tasks 4, 5.
  - `GalleryRepository.savePhoto(String sourcePath, {String? filename})` — consistent across Tasks 4, 5.
  - `CaptureQueue` constructor: `{applyStyleToJpeg, savePhoto, topStatusController, pendingCapturesStore}` — consistent across Tasks 6, 8.
  - `recoverPendingCaptures()` — consistent in Tasks 7, 8.
  - Filename derivation `'Klik_${p.basename(capture.rawJpegPath).replaceAll(RegExp(r'\.[^.]+$'), '')}'` — consistent in Task 6 spec and test.
