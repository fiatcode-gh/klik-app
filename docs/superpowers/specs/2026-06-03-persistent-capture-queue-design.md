# Persistent Capture Queue Spec

**Date:** 2026-06-03
**Status:** Draft — pending review
**Origin TODO:** `journals/2026_05_21.md:26` — "revisit [[Klik App]] persistent queue across app kill"

## Background

`CaptureQueue` is a memory-only singleton on the root Dart isolate. When Android kills the process (swipe-away from recents, OOM, SIGTERM under memory pressure), every capture in `pending` or `styling` state is lost. The raw JPEG files written by the `camera` plugin to `Context.getCacheDir()` are stranded until the OS reclaims the cache dir. The app re-launches with no knowledge of the lost work.

The async-capture-pipeline spec (`docs/superpowers/specs/2026-05-21-async-capture-pipeline-design.md`) explicitly listed this as "best-effort across app backgrounding only" — out of scope at the time. This spec revisits it.

## Goal

Make the capture pipeline durable across process death. If the OS kills the app while captures are still developing, the next launch should rehydrate the in-flight queue and resume processing. Re-saves must not create duplicate files in DCIM.

## Non-goals

- Warn-before-close UX. The TODO lists this as the alternative escalation; persistence is the chosen path. Re-evaluate after real-world data.
- Cleanup of leaked temp files (raw + styled JPEGs left in the cache dir after `SavePhoto` succeeds). Orthogonal — separate fix.
- Eviction of `completed` entries from in-memory `CaptureQueueState`. Soft cap applies to in-flight only; `completed` grows without bound today. Separate refactor.
- iOS-specific work. The persistence path is platform-agnostic via `path_provider`; iOS isn't configured per AGENTS.md.
- Telemetry channel for recovery events (e.g. `klik.recovery`). Follow-up.
- New UI for the recovery state. The existing `TopStatusController` already shows `Developing N photos…` for in-flight entries, so the UX matches a live capture.
- Retry-on-failure for in-flight entries that fail on recovery (e.g. permission revoked). The existing failure path applies: toast + `failed` state.

## High-level architecture

A new **`PendingCapturesStore`** owns serialization of in-flight captures to `{appSupport}/pending_captures.json`. `CaptureQueue` calls it on two transitions: enqueue (append) and terminal transition (remove — the in-flight list is empty after the transition). A boot-time `recoverPendingCaptures()` reads the manifest and re-enqueues each entry into the queue; the existing `_drainLoop` picks them up.

Idempotency of the save step is the keystone: a deterministic filename derived from `rawJpegPath` means a recovery re-save overwrites the same MediaStore row, never creates a duplicate.

## Components

### New: `PendingCapturesStore` — `lib/features/capture_queue/data/stores/pending_captures_store.dart`

Single responsibility: read/write the manifest. No domain knowledge, no styling, no save.

```dart
class PendingCapturesStore {
  Future<List<PendingCaptureEntry>> read();
  Future<void> write(List<PendingCaptureEntry> entries);
}
```

**File path:** `{getApplicationSupportDirectory()}/pending_captures.json`. On Android that's `Context.getFilesDir()` (i.e. `/data/data/<pkg>/files/pending_captures.json`) — survives cache dir cleanup, not user-visible. Picked over `getTemporaryDirectory()` (OS reclaim) and `getApplicationDocumentsDirectory()` (user-visible).

**Read behavior — fail-open:**
- File missing → `[]` (first launch).
- File present but not parseable as JSON, or `version != 1` → log a warning, rename the bad file to `pending_captures.json.corrupt-<unix-ms>`, return `[]`. Don't crash; keep evidence for debugging.
- Each entry's `rawJpegPath` is `File(...).exists()`-checked at load time. If a file is gone (OS reclaimed the cache dir between sessions), the entry is dropped from the rehydrated list and not re-added to the manifest. No JPEG checksum — existence is sufficient.

**Write behavior — atomic, serialized, fire-and-forget:**

```dart
Future<void> write(List<PendingCaptureEntry> entries) async {
  await _pendingWrite;                       // serialize with the previous write
  final completer = Completer<void>();
  _pendingWrite = completer.future;
  try {
    final json = _encode(entries);            // small, sub-ms
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(json);
    await tmp.rename(_file.path);             // atomic on POSIX
  } finally {
    completer.complete();
  }
}
```

A `_pendingWrite: Future<void>?` field chains writes on the single root isolate without locks. The `enqueue` call site still does `unawaited(store.write(...))` — the queue's own `enqueue` returns immediately so the shutter latency is unchanged. If the process dies between two queued writes, the last completed write is the truth; the in-flight one is dropped (a transient state we accept).

### New: `PendingCaptureEntry` — `lib/features/capture_queue/domain/entities/pending_capture_entry.dart`

```dart
class PendingCaptureEntry extends Equatable {
  final String id;
  final String rawJpegPath;
  final CameraStyle? style;
  // copyWith + Equatable
}
```

Distinct from `QueuedCapture` because the persisted shape is a strict subset (no transient paths, no state) and we don't want the two to drift.

### New: `recoverPendingCaptures()` — `lib/features/capture_queue/recover_pending_captures.dart`

```dart
Future<void> recoverPendingCaptures() async {
  final store = sl<PendingCapturesStore>();
  final queue = sl<CaptureQueue>();
  final entries = await store.read();
  for (final entry in entries) {
    queue.enqueue(rawJpegPath: entry.rawJpegPath, style: entry.style);
  }
}
```

No domain logic to test in isolation — the testable surface is `PendingCapturesStore.read` + `CaptureQueue.enqueue`.

## File format

```json
{
  "version": 1,
  "captures": [
    { "id": "cap-7", "rawJpegPath": "/data/.../CAP1735123456789.jpg", "style": "velvia50" },
    { "id": "cap-8", "rawJpegPath": "/data/.../CAP1735123456790.jpg", "style": null }
  ]
}
```

- `style` serialized as enum name (string), deserialized back. `null` is the raw passthrough case.
- `state` is **not** persisted. On load, every entry is treated as `pending` — the worker doesn't need to distinguish "pending" from "styling" because it picks the first `pending` capture via `_firstPending()`. A capture that was `styling` at kill time is treated identically: re-styled from the raw file (overwrites the old styled file, same path).
- `styledJpegPath` and `savedFilePath` are **not** persisted — recomputed by the pipeline.
- A `version: 1` field is in the envelope so we can change the schema later without crashing on old files (the store logs and starts fresh on a version mismatch).

## Modified: `SavePhoto` — `lib/features/gallery/domain/usecases/save_photo.dart`

```dart
class SavePhoto {
  Future<Either<Failure, String>> call(
    String sourcePath, {
    String? filename,   // new, optional
  });
}
```

Passes `filename` through to `GalleryLocalDataSource.savePhoto`, which uses it as the `title` argument to `PhotoManager.editor.saveImageWithPath`. For the capture-queue caller, the filename is derived from `rawJpegPath`; for share/copy callers, the parameter is omitted and the existing timestamp-based naming is preserved.

## Modified: `GalleryLocalDataSource.savePhoto` — `lib/features/gallery/data/datasources/gallery_local_data_source.dart`

```dart
Future<Either<Failure, String>> savePhoto(
  String sourcePath, {
  String? filename,
}) async {
  // existing permission + name-gen logic
  final title = filename ?? _generateTimestampName();
  // existing saveImageWithPath(sourcePath, title: title, relativePath: 'DCIM/Klik')
}
```

## Modified: `CaptureQueue` — `lib/features/capture_queue/domain/services/capture_queue.dart`

**Constructor change:** add `required this.pendingCapturesStore`.

**Two new write call sites** (`unawaited` so the shutter path stays non-blocking):

1. **`enqueue()`** — after appending to in-memory state:
   ```dart
   unawaited(pendingCapturesStore.write(_serializeInFlight()));
   ```

2. **`_process()`** — after the terminal `completed`/`failed` transition:
   ```dart
   _transition(capture.id, /* terminal state */);
   unawaited(pendingCapturesStore.write(_serializeInFlight()));
   ```

The `pending → styling` transition does **not** trigger a write — the in-flight set is unchanged across that transition (state is not persisted), so writing would be a no-op. I/O happens only when the set of in-flight captures changes.

**Private helper `_serializeInFlight()`** converts in-memory state to the persisted shape: drop terminal states, drop transient paths (`styledJpegPath`, `savedFilePath`), keep only `{id, rawJpegPath, style}` per entry.

**Modified save call inside `_process()`** to pass the deterministic filename:
```dart
final stem = p.basename(capture.rawJpegPath).replaceAll(RegExp(r'\.[^.]+$'), '');
final filename = 'Klik_$stem';
final saveResult = await _savePhoto(styledPath, filename: filename);
```

`p.basename` comes from `package:path` (already a dependency, used by `apply_style_to_jpeg.dart:12`). `rawJpegPath` is `CAP1735123456789.jpg` from the camera plugin; the regex strips any extension defensively (Android camera plugin uses `.jpg`; future platforms may differ). The resulting filename is `Klik_CAP1735123456789.jpg`.

## Modified: `initDependencies` — `lib/core/di/injection_container.dart`

```dart
sl.registerLazySingleton<PendingCapturesStore>(() => PendingCapturesStore());
```

## Modified: `main.dart`

```dart
await initDependencies();
await recoverPendingCaptures();
runApp(const KlikApp());
```

## Data flow on next launch

1. `main` runs → `initDependencies` registers `PendingCapturesStore`.
2. `recoverPendingCaptures` reads `{appSupport}/pending_captures.json`. Missing/corrupt/wrong-version → empty list, no error.
3. Each entry: existing `id` discarded (process-local anyway), new `id` minted by `enqueue`, state treated as `pending`, re-enqueued into `CaptureQueue`.
4. Each `enqueue` fires `unawaited(_drainLoop())`. The worker picks the first `pending` capture.
5. The pipeline runs `ApplyStyleToJpeg` (idempotent — overwrites the existing styled file at the same path) then `SavePhoto` with the deterministic filename.
6. The first `SavePhoto` call triggers `requestPermissionExtend()` from `photo_manager` — same flow as a fresh capture. If permission was revoked, the prompt appears; if granted, recovery is silent.
7. On `completed` or `failed` transition, the manifest is rewritten with an empty in-flight list. The file remains on disk (small, empty) until the next manifest write.

## Idempotency contract

There is a small window where the process is killed *after* `SavePhoto` succeeded at the MediaStore level but *before* the manifest is rewritten without that entry. On next launch:

- The worker re-styles the capture (no harm — overwrites the styled file with identical bytes).
- The worker re-saves with the same `Klik_CAP{ts}.jpg` filename.
- `PhotoManager.editor.saveImageWithPath` with a matching `title` overwrites the existing MediaStore row (documented behavior).

The result is a single, correct file in DCIM, not a duplicate. The deterministic filename is the keystone of the whole idempotency story.

## Testing

### New: `test/features/capture_queue/data/stores/pending_captures_store_test.dart`

Temp-file-backed (follow the `_MockPathProvider` pattern from `apply_style_to_jpeg_test.dart:9-13`):

- `write` then `read` returns the same list (single entry).
- `write` then `read` with multiple entries preserves order.
- `read` on a missing file returns `[]`.
- `read` on a corrupt JSON file moves it aside (`pending_captures.json.corrupt-<ts>`) and returns `[]`.
- `read` on a `version != 1` file moves it aside and returns `[]`.
- Concurrent `write` calls are serialized — final on-disk content matches the last call. (`unawaited` two writes; `await` both; inspect.)
- Atomicity: leave a stale `.tmp` file present; next `write` still succeeds; the `.tmp` is overwritten (no stale state).
- Entries with non-existent `rawJpegPath` are dropped on read.

### New: `test/features/capture_queue/recover_pending_captures_test.dart`

- Reads from a stubbed store, calls `enqueue` on a stubbed queue once per entry.
- Empty store → zero enqueues, no error.
- Store returns 3 entries → queue receives 3 `enqueue` calls with the right `rawJpegPath` and `style`.

### Modified: `test/features/capture_queue/domain/services/capture_queue_test.dart`

Wire in a `_MockPendingCapturesStore` and add coverage for the two new write call sites:

- Successful enqueue → store receives a `write` call with one entry.
- `pending → styling` transition → store does **not** receive a `write` call (in-flight set unchanged, no I/O).
- Terminal `completed` transition → store receives a `write` call with zero in-flight entries.
- Style failure (terminal) → store receives a `write` call with zero in-flight entries.
- Store is **not** called for transient UI updates (e.g. `_updateDevelopingStatus`).
- Save call uses the deterministic filename: `savePhoto(styledPath, filename: 'Klik_CAP{ts}.jpg')`.

### Modified: gallery save tests

- `SavePhoto` with `filename: 'Klik_CAP123.jpg'` → `saveImageWithPath` is called with `title: 'Klik_CAP123.jpg'`.
- `SavePhoto` with no `filename` → existing timestamp-based naming still works (assert the format, not the exact value).

### Manual / integration gate (not unit-tested)

- Cold-launch the app, capture 3 photos in rapid burst, swipe-kill from recents during the `Developing…` phase. Relaunch. All 3 should appear in `DCIM/Klik` with the correct filenames, no duplicates, no missing files.
- Repeat with a styled capture (Velvia) to confirm the styled output is the one that lands in DCIM, not the raw.
- Repeat after revoking gallery permission between sessions. First recovery save should trigger the permission prompt; subsequent saves should proceed.

### Coverage target

Existing `capture_queue_test.dart` is 371 lines; project runs `flutter test --coverage` per AGENTS.md. New code should land with line coverage ≥ 90% for the store, ≥ 80% for the modified `CaptureQueue` paths.

## Files touched

**New:**
- `lib/features/capture_queue/data/stores/pending_captures_store.dart`
- `lib/features/capture_queue/domain/entities/pending_capture_entry.dart`
- `lib/features/capture_queue/recover_pending_captures.dart`
- `test/features/capture_queue/data/stores/pending_captures_store_test.dart`
- `test/features/capture_queue/recover_pending_captures_test.dart`

**Modified:**
- `lib/features/capture_queue/domain/services/capture_queue.dart` — store dep + 3 write sites + deterministic filename in save call
- `lib/features/gallery/domain/usecases/save_photo.dart` — optional `filename` parameter
- `lib/features/gallery/data/datasources/gallery_local_data_source.dart` — accept and use `filename`
- `lib/core/di/injection_container.dart` — register `PendingCapturesStore`
- `lib/main.dart` — call `recoverPendingCaptures()` after `initDependencies`
- `test/features/capture_queue/domain/services/capture_queue_test.dart` — mock store, cover new write sites + filename
- Gallery save tests — cover new `filename` parameter

**Untouched:** `QueuedCapture`, `CaptureQueueState`, `CameraBloc`, `HomePage`, `CameraPage`, `GalleryThumbnailButton`, `TopStatusController`, the camera plugin, the Android manifest, the soft cap, the drain loop, the film-emulation pipeline, the gallery domain (except the `SavePhoto` parameter).
