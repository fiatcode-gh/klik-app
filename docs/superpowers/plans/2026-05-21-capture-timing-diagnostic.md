# Capture Timing Diagnostic Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add per-stage `Stopwatch` timing logs to the photo capture pipeline so the next optimization round picks a lever based on data instead of guesses.

**Architecture:** Two surgical edits. `CameraLocalDataSource.capturePhoto` gets a stopwatch around the native `takePicture` call. `ApplyStyleToJpeg.call` gets stopwatches around the six post-capture stages plus a width/height ground-truth log on the decoded source. All logs go to a single `klik.capture_timing` channel so logcat / `flutter logs` filtering gives a clean readout.

**Tech Stack:** `Stopwatch` (`dart:core`), `developer.log` (`dart:developer`). No new dependencies. No tests — timing is a runtime observation, not a unit-testable property. This is a throwaway diagnostic spike; values inform a follow-up spec, then the instrumentation gets removed or gated.

---

## Files to modify

- `lib/features/camera/data/datasources/camera_local_data_source.dart` — add `dart:developer` import, wrap `takePicture` with a `Stopwatch`.
- `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart` — wrap each of six post-capture stages with a `Stopwatch`; replace the existing `_loadLut` cache-miss log with a richer line that includes timing and explicit cache hit/miss status; add a width/height log on the decoded source.

No new files. No test files.

---

## Log channel and format

All log lines use:

```dart
developer.log(
  'stage=<name> ms=<int>[ width=<n> height=<n>][ cache=<hit|miss>]',
  name: 'klik.capture_timing',
);
```

Expected per-capture output (styled path, warm cache):

```
stage=takePicture ms=850
stage=decodeJpeg ms=180 width=4032 height=3024
stage=loadLut ms=0 cache=hit
stage=renderShader ms=90
stage=toByteData ms=220
stage=encodeJpeg ms=1300
stage=writeBytes ms=40
```

`style == null` short-circuits `ApplyStyleToJpeg.call` early — in that case only `stage=takePicture` logs. That non-styled floor is itself useful data.

---

## Task 1: Instrument `takePicture` in the camera local data source

**Files:**
- Modify: `lib/features/camera/data/datasources/camera_local_data_source.dart`

**Rationale:** Stage 1 (native `CameraController.takePicture`) is the first unknown. The plugin returns an `XFile` after the platform finishes the capture — we want the wall-clock from "Dart called `takePicture`" to "Dart got the file path back."

- [ ] **Step 1: Add the `dart:developer` import**

Open `lib/features/camera/data/datasources/camera_local_data_source.dart`. At the top of the imports block, add:

```dart
import 'dart:developer' as developer;
```

Place it as the first `dart:` import, above `package:camera/camera.dart`. The full imports block should become:

```dart
import 'dart:developer' as developer;

import 'package:camera/camera.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/core/services/permission_service.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart' as domain;
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
```

- [ ] **Step 2: Wrap `takePicture` with a `Stopwatch`**

Find `capturePhoto` (around line 133). The current body of the `try` block is:

```dart
      if (_controller == null || !_controller!.value.isInitialized) {
        return left(CameraFailure(message: 'Camera not initialized'));
      }

      final XFile image = await _controller!.takePicture();
      return right(image.path);
```

Replace with:

```dart
      if (_controller == null || !_controller!.value.isInitialized) {
        return left(CameraFailure(message: 'Camera not initialized'));
      }

      final takePictureSw = Stopwatch()..start();
      final XFile image = await _controller!.takePicture();
      takePictureSw.stop();
      developer.log(
        'stage=takePicture ms=${takePictureSw.elapsedMilliseconds}',
        name: 'klik.capture_timing',
      );
      return right(image.path);
```

No other change in this file.

- [ ] **Step 3: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos, no new warnings. Confirm `developer` is recognized and `Stopwatch` doesn't trigger any lint.

- [ ] **Step 4: Run tests**

Run: `fvm flutter test`

Expected: 91 tests pass. No test exercises `capturePhoto` directly (the camera plugin can't run in a host VM), and the instrumentation is purely additive — no behavior change. If any test fails, it's a pre-existing flake; do not fix as part of this task.

- [ ] **Step 5: Format**

Run: `fvm dart format .`

Expected: either clean, or the modified file gets re-formatted. Either is fine.

- [ ] **Step 6: Commit**

```bash
git add lib/features/camera/data/datasources/camera_local_data_source.dart
git commit -m "$(cat <<'EOF'
chore(camera): instrument takePicture wall-clock

Diagnostic Stopwatch around the native takePicture call. Logs to
klik.capture_timing channel for logcat filtering. First of two
instrumentation commits — apply-style stages land next. To be removed
or gated once we extract the timings and ship a real fix.
EOF
)"
```

---

## Task 2: Instrument the apply-style pipeline stages

**Files:**
- Modify: `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart`

**Rationale:** Six post-capture stages run inside `ApplyStyleToJpeg.call`. Each gets a `Stopwatch`. The `decodeJpeg` log also carries `width=… height=…` so we ground-truth what `.ultraHigh` actually negotiated — the journal's explicit open question.

- [ ] **Step 1: Instrument the decode stage and add the ground-truth dimensions log**

Find the block in `call(...)` (around lines 32-33):

```dart
      // Decode the captured JPEG into a ui.Image.
      final srcBytes = await File(jpegPath).readAsBytes();
      final srcImage = await _decodeImage(srcBytes);
```

Replace with:

```dart
      // Decode the captured JPEG into a ui.Image.
      final decodeSw = Stopwatch()..start();
      final srcBytes = await File(jpegPath).readAsBytes();
      final srcImage = await _decodeImage(srcBytes);
      decodeSw.stop();
      developer.log(
        'stage=decodeJpeg ms=${decodeSw.elapsedMilliseconds} '
        'width=${srcImage.width} height=${srcImage.height}',
        name: 'klik.capture_timing',
      );
```

The width/height fields are the answer to "what did `.ultraHigh` actually resolve to."

- [ ] **Step 2: Instrument the LUT load stage and replace the existing cache-miss log**

Find this block inside the `try` block after the decode (around lines 35-37):

```dart
        // LUT is cached after first decode per style (avoids ~100-200ms
        // re-decode per capture).
        final lutImage = await _loadLut(style);
```

Replace with:

```dart
        // LUT is cached after first decode per style (avoids ~100-200ms
        // re-decode per capture).
        final lutCacheHit = _lutCache.containsKey(style);
        final lutSw = Stopwatch()..start();
        final lutImage = await _loadLut(style);
        lutSw.stop();
        developer.log(
          'stage=loadLut ms=${lutSw.elapsedMilliseconds} '
          'cache=${lutCacheHit ? "hit" : "miss"}',
          name: 'klik.capture_timing',
        );
```

The `containsKey` check has to happen *before* `_loadLut` runs, because the call populates the cache on a miss — checking after would always show "hit".

Now find the existing `developer.log` call inside `_loadLut` (around lines 102-105):

```dart
    _lutCache[style] = image;
    developer.log(
      'ApplyStyleToJpeg: decoded LUT for $style (cache miss)',
      name: 'klik.apply_style_to_jpeg',
    );
    return image;
```

The new instrumented log line at the call site subsumes this one (it carries timing and explicit hit/miss). Remove the redundant log so the helper goes back to:

```dart
    _lutCache[style] = image;
    return image;
```

The `name: 'klik.apply_style_to_jpeg'` channel is now only used by the error path in the outer `catch`. Leave that one alone — error logs and timing logs use distinct channels by design.

- [ ] **Step 3: Instrument the shader render stage**

Find this block (around lines 38-43):

```dart
        // Render the source through the shader to a new ui.Image.
        final styled = await _renderThroughShader(
          program: _program!,
          source: srcImage,
          lut: lutImage,
        );
```

Replace with:

```dart
        // Render the source through the shader to a new ui.Image.
        final renderSw = Stopwatch()..start();
        final styled = await _renderThroughShader(
          program: _program!,
          source: srcImage,
          lut: lutImage,
        );
        renderSw.stop();
        developer.log(
          'stage=renderShader ms=${renderSw.elapsedMilliseconds}',
          name: 'klik.capture_timing',
        );
```

- [ ] **Step 4: Instrument the `toByteData` readback stage**

Find this block (around lines 45-49):

```dart
          // Encode the styled image to JPEG and write to disk.
          // Use rawRgba to skip the PNG round-trip (saves 1.2-3.5s on 12MP).
          final rawData = await styled.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
```

Replace with:

```dart
          // Encode the styled image to JPEG and write to disk.
          // Use rawRgba to skip the PNG round-trip (saves 1.2-3.5s on 12MP).
          final readbackSw = Stopwatch()..start();
          final rawData = await styled.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          readbackSw.stop();
          developer.log(
            'stage=toByteData ms=${readbackSw.elapsedMilliseconds}',
            name: 'klik.capture_timing',
          );
```

- [ ] **Step 5: Instrument the isolate JPEG encode stage**

Find this block (around lines 57-64):

```dart
          // Build a transferable view — zero-copy move across the isolate
          // boundary (avoids the ~48 MB deep-copy and ~50-100 ms overhead).
          final transferable = TransferableTypedData.fromList([rgbaBytes]);

          // Hand the per-pixel encode off the UI isolate.
          final jpegBytes = await Isolate.run(
            () => _encodeJpegFromRgba(transferable, width, height),
          );
```

Replace with:

```dart
          // Build a transferable view — zero-copy move across the isolate
          // boundary (avoids the ~48 MB deep-copy and ~50-100 ms overhead).
          // Stopwatch covers the full round-trip: transferable construction,
          // isolate send, worker encode, and result return.
          final encodeSw = Stopwatch()..start();
          final transferable = TransferableTypedData.fromList([rgbaBytes]);

          // Hand the per-pixel encode off the UI isolate.
          final jpegBytes = await Isolate.run(
            () => _encodeJpegFromRgba(transferable, width, height),
          );
          encodeSw.stop();
          developer.log(
            'stage=encodeJpeg ms=${encodeSw.elapsedMilliseconds}',
            name: 'klik.capture_timing',
          );
```

- [ ] **Step 6: Instrument the file write stage**

Find this block (around lines 66-71):

```dart
          final tempDir = await getTemporaryDirectory();
          final outPath = p.join(
            tempDir.path,
            '${p.basenameWithoutExtension(jpegPath)}_styled.jpg',
          );
          await File(outPath).writeAsBytes(jpegBytes);
          return right(outPath);
```

Replace with:

```dart
          final tempDir = await getTemporaryDirectory();
          final outPath = p.join(
            tempDir.path,
            '${p.basenameWithoutExtension(jpegPath)}_styled.jpg',
          );
          final writeSw = Stopwatch()..start();
          await File(outPath).writeAsBytes(jpegBytes);
          writeSw.stop();
          developer.log(
            'stage=writeBytes ms=${writeSw.elapsedMilliseconds}',
            name: 'klik.capture_timing',
          );
          return right(outPath);
```

- [ ] **Step 7: Run analyzer**

Run: `fvm flutter analyze`

Expected: same 3 pre-existing infos, no new warnings. The `developer` import was already present at line 1 (`import 'dart:developer' as developer;`), so no new import is needed. Watch for: any "unused local variable" warning on the Stopwatch handles (means a `.stop()` or log line got dropped).

- [ ] **Step 8: Run tests**

Run: `fvm flutter test`

Expected: 91 tests pass. The only test that exercises `ApplyStyleToJpeg` is the null-style passthrough — it returns early before any instrumented stage runs, so it is unaffected.

- [ ] **Step 9: Format**

Run: `fvm dart format .`

Expected: clean, or `apply_style_to_jpeg.dart` gets re-wrapped. Either is fine; stage the result with the same commit.

- [ ] **Step 10: Commit**

```bash
git add lib/features/camera/domain/usecases/apply_style_to_jpeg.dart
git commit -m "$(cat <<'EOF'
chore(camera): instrument apply-style pipeline stages

Stopwatch around each post-capture stage in ApplyStyleToJpeg: decode,
loadLut (with cache hit/miss), renderShader, toByteData, encodeJpeg
(isolate round-trip), writeBytes. decodeJpeg log carries width/height
so we ground-truth what ResolutionPreset.ultraHigh actually
negotiated. All logs on klik.capture_timing channel. Replaces the
prior cache-miss-only log (subsumed by the new richer line).
EOF
)"
```

---

## Task 3: Manual verification on device

**Files:** none modified.

**Rationale:** Timing is a runtime observation. The only meaningful verification is reading the actual numbers off a physical device in release mode and confirming they match the spec's expected log shape.

- [ ] **Step 1: Build and install on a physical Android device in release mode**

```bash
fvm flutter run --release -d <device-id>
```

Release mode is required — debug mode adds significant overhead and produces unrepresentative timings.

- [ ] **Step 2: Start log capture filtered by the new channel**

In a separate terminal:

```bash
fvm flutter logs --device-id <device-id> | grep klik.capture_timing
```

Or use Android Studio Logcat with tag filter `klik.capture_timing`.

- [ ] **Step 3: Take five captures with the same non-null style**

Open the camera page → tap settings → select a style (e.g. Velvia 50) → close menu → tap shutter five times in a row.

**Expected log output** (per capture):

```
stage=takePicture ms=…
stage=decodeJpeg ms=… width=… height=…
stage=loadLut ms=… cache=…
stage=renderShader ms=…
stage=toByteData ms=…
stage=encodeJpeg ms=…
stage=writeBytes ms=…
```

The FIRST capture should log `cache=miss` on `loadLut`. Captures 2-5 should log `cache=hit` on `loadLut` with `ms=0` (or very close).

- [ ] **Step 4: Take one capture with `style=null` (no style)**

Open the camera page → tap settings → select "None" (no filter) → close menu → tap shutter.

**Expected log output:**

```
stage=takePicture ms=…
```

Only one line. `ApplyStyleToJpeg.call` returns early on `style == null`, so no apply-style stages fire. That single-line floor is the cost of the non-styled path.

- [ ] **Step 5: Cross-check the resolution against the saved file**

Pull a recent capture and inspect:

```bash
adb pull /storage/emulated/0/Pictures/<app-folder>/<filename>.jpg /tmp/
file /tmp/<filename>.jpg
```

The dimensions reported by `file` should match the `width=… height=…` in the `decodeJpeg` log line. (`file` reports the JPEG header dimensions, which is what was captured.)

If `width=3840 height=2160` (or close), `.ultraHigh` is honored and dropping to `.veryHigh` is the next resolution lever to try.

If `width` ≈ sensor max (12+ MP, e.g. `4032 × 3024` or higher), `.ultraHigh` fell back to `.max`. That alone explains a chunk of the wall-clock; dropping to `.veryHigh` is even more valuable.

- [ ] **Step 6: Record the numbers**

Write the per-stage timings, the cache behavior, and the resolution into a short note — append to the spec, paste into the conversation, or stash in a scratch file. The follow-up brainstorming round consumes this data to pick the next lever.

Suggested minimal table:

| Stage         | Capture 1 (cold) | Capture 2 (warm) | Capture 3 | Capture 4 | Capture 5 |
|---------------|------------------|------------------|-----------|-----------|-----------|
| takePicture   |                  |                  |           |           |           |
| decodeJpeg    |                  |                  |           |           |           |
| loadLut       |                  |                  |           |           |           |
| renderShader  |                  |                  |           |           |           |
| toByteData    |                  |                  |           |           |           |
| encodeJpeg    |                  |                  |           |           |           |
| writeBytes    |                  |                  |           |           |           |
| **Total**     |                  |                  |           |           |           |

Plus: `decodeJpeg width=… height=…` (one value — should be constant across captures).

- [ ] **Step 7: No commit for this task**

Verification-only. If everything looks right, mark all checkboxes complete and hand the numbers off to the next brainstorming round.

---

## Self-review

**Spec coverage:**

- "Stages to time" (spec) — 7 stages enumerated → Task 1 covers stage 1; Task 2 Steps 1-6 cover stages 2-7.
- "Plus one ground-truth log: width × height of the decoded source" (spec) → covered in Task 2 Step 1 (`decodeJpeg` log carries `width=… height=…`).
- "Log format: developer.log with name 'klik.capture_timing'" (spec) → every log line in Tasks 1-2 uses this exact channel and format.
- "loadLut log includes cache=hit|miss" (spec) → covered in Task 2 Step 2.
- "`style == null` short-circuits — only stage 1 logs" (spec) → preserved by instrumenting *inside* the `try` block after the null check; Task 3 Step 4 verifies this empirically.
- "Verification plan" (spec, 6 steps) → 1:1 with Task 3 Steps 1-6.

**Placeholder scan:** No TBDs, no "implement later", no "similar to Task N". Every step has either an exact command, a complete code block, or an explicit expected outcome.

**Type consistency:** All Stopwatch handles are local variables with `Sw` suffix (`takePictureSw`, `decodeSw`, `lutSw`, `renderSw`, `readbackSw`, `encodeSw`, `writeSw`). Log channel name is exactly `klik.capture_timing` in every site. Stage names in log messages are exactly: `takePicture`, `decodeJpeg`, `loadLut`, `renderShader`, `toByteData`, `encodeJpeg`, `writeBytes` — same strings used in the spec's expected output, the task headers, and the verification table.

**Plan tightness:** Two source-code tasks (one commit each), one verification task (no commit). Total 16 steps across 3 tasks.
