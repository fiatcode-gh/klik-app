# Capture Speed Optimization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cut photo capture wall-clock from ~3s to ~1-1.5s by reducing capture resolution and caching the decoded LUT image.

**Architecture:** Two surgical edits — no new files, no architectural changes. The wall-clock win comes from scaling down every downstream step proportionally (resolution lever) plus eliminating a redundant per-capture decode (LUT cache).

**Tech Stack:** Flutter `camera` plugin (existing), `dart:ui` `Image`/`FragmentProgram` (existing), no new dependencies.

---

## Files to modify

- `lib/features/camera/data/datasources/camera_local_data_source.dart` — change one constructor arg.
- `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart` — add LUT cache field, `_loadLut` helper, rewire `call(...)` to use it, add diagnostic log.

No new files. No test files added (formal unit test for the cache would require invasive `rootBundle.load` mocking; spec deliberately uses a `developer.log` for manual verification instead).

---

## Task 1: Reduce capture resolution to ultraHigh (4K, ~8MP)

**Files:**
- Modify: `lib/features/camera/data/datasources/camera_local_data_source.dart`

**Rationale:** The `CameraController` is currently constructed with `ResolutionPreset.max` (sensor max — 12-48MP). Changing to `ResolutionPreset.ultraHigh` (~3840×2160 ≈ 8MP) cuts every downstream step (decode, render, encode) proportionally and also speeds up the native `takePicture` itself.

- [ ] **Step 1: Locate the current preset**

Open `lib/features/camera/data/datasources/camera_local_data_source.dart`. Find the `_controller = CameraController(...)` block around line 67. The current second positional argument is `ResolutionPreset.max`.

- [ ] **Step 2: Change the preset**

Replace `ResolutionPreset.max` with `ResolutionPreset.ultraHigh`. The full constructor call should read:

```dart
_controller = CameraController(
  backCamera,
  ResolutionPreset.ultraHigh,
  enableAudio: false,
  imageFormatGroup: ImageFormatGroup.jpeg,
);
```

No other change in this file.

- [ ] **Step 3: Run analyzer and tests**

```bash
fvm flutter analyze
fvm flutter test
```

Expected: analyze unchanged (same 3 pre-existing infos), all 91 tests still pass. No new failures — none of the existing tests assert on the resolution preset.

- [ ] **Step 4: Commit**

```bash
git add lib/features/camera/data/datasources/camera_local_data_source.dart
git commit -m "perf(camera): drop capture resolution from max to ultraHigh

ResolutionPreset.max captured at sensor's full resolution (12-48MP),
which dominated capture wall-clock. ultraHigh targets ~4K (~8MP) per
the plugin docs — still high quality, but 3x less pixel data through
the decode/shader/encode pipeline. Combined with existing isolate +
zero-copy optimizations, expected capture wall-clock ~1-1.5s
(was ~3s)."
```

---

## Task 2: Cache decoded LUT image in ApplyStyleToJpeg

**Files:**
- Modify: `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart`

**Rationale:** Each capture currently does `rootBundle.load(...)` plus `ui.instantiateImageCodec` for the same LUT PNG — about 100-200ms wasted on every capture. A `Map<CameraStyle, ui.Image>` cache keyed on style avoids re-decoding. Bounded to 5 entries (one per `CameraStyle`).

- [ ] **Step 1: Add the cache field**

Find the field declarations near the top of the `ApplyStyleToJpeg` class:

```dart
class ApplyStyleToJpeg {
  static const _shaderAsset = 'assets/shaders/film_emulation.frag';

  ui.FragmentProgram? _program;
```

Add a new field below `_program`:

```dart
class ApplyStyleToJpeg {
  static const _shaderAsset = 'assets/shaders/film_emulation.frag';

  ui.FragmentProgram? _program;
  final Map<CameraStyle, ui.Image> _lutCache = {};
```

- [ ] **Step 2: Add the `_loadLut` helper**

At the bottom of the `ApplyStyleToJpeg` class (just before the closing `}` of the class), add this method:

```dart
  Future<ui.Image> _loadLut(CameraStyle style) async {
    final cached = _lutCache[style];
    if (cached != null) return cached;
    final bytes = await rootBundle.load(style.lutAssetPath);
    final image = await _decodeImage(bytes.buffer.asUint8List());
    _lutCache[style] = image;
    developer.log(
      'ApplyStyleToJpeg: decoded LUT for $style (cache miss)',
      name: 'klik.apply_style_to_jpeg',
    );
    return image;
  }
```

The log fires only on cache miss — so during a manual test it should fire once per style, even across multiple captures.

- [ ] **Step 3: Replace the inline LUT decode in `call`**

Find this block inside `call(...)` (around lines 33-37 of the current file):

```dart
final srcImage = await _decodeImage(srcBytes);
try {
  // Load the LUT PNG into a ui.Image.
  final lutByteData = await rootBundle.load(style.lutAssetPath);
  final lutImage = await _decodeImage(lutByteData.buffer.asUint8List());
  try {
```

Replace with:

```dart
final srcImage = await _decodeImage(srcBytes);
try {
  // LUT is cached after first decode per style (avoids ~100-200ms
  // re-decode per capture).
  final lutImage = await _loadLut(style);
  try {
```

The `try { ... }` block that follows is unchanged.

- [ ] **Step 4: Remove the `lutImage.dispose()` finally**

Further down in `call(...)`, find the `finally` block that disposes `lutImage` (around line 78-80 of the current file):

```dart
        } finally {
          lutImage.dispose();
        }
      } finally {
        srcImage.dispose();
      }
```

The cache now owns `lutImage`, so the inner `finally` must NOT dispose it. Collapse the two-level finally for `lutImage` and `srcImage` into a single `finally` for `srcImage` only:

```dart
        }
      } finally {
        srcImage.dispose();
      }
```

The `styled.dispose()` finally (one level deeper, at the bottom of the innermost try) and the `picture.dispose()` finally (inside `_renderThroughShader`) are unchanged. Only the LUT moves to cache ownership.

- [ ] **Step 5: Run analyzer**

```bash
fvm flutter analyze
```

Expected: same 3 pre-existing infos, no new warnings. Pay particular attention to "unused field" or "unused import" warnings — `developer` should still be in scope (it's already imported at line 1).

- [ ] **Step 6: Run tests**

```bash
fvm flutter test
```

Expected: 91 tests pass. The only test that exercises `ApplyStyleToJpeg` is the null-style passthrough in `test/features/camera/domain/usecases/apply_style_to_jpeg_test.dart`, which doesn't touch the cache code path. No new test is added for the cache (per spec).

- [ ] **Step 7: Format**

```bash
fvm dart format .
```

Expected: clean (no files changed). If a file changed, stage that diff with the same commit.

- [ ] **Step 8: Commit**

```bash
git add lib/features/camera/domain/usecases/apply_style_to_jpeg.dart
git commit -m "perf(camera): cache decoded LUT image across captures

Every capture re-decoded the same LUT PNG (rootBundle.load +
ui.instantiateImageCodec) at ~100-200ms cost. Cache the decoded
ui.Image keyed on CameraStyle; cache is bounded by the 5 styles and
lives for the singleton lifetime. Adds a developer.log on cache miss
for manual verification."
```

---

## Task 3: Manual verification on device

This is the only meaningful test for the resolution change (no unit test can verify what the plugin actually negotiates with the hardware).

- [ ] **Step 1: Build and install the app on a physical Android device**

```bash
fvm flutter run --release -d <device-id>
```

Use release mode — debug mode adds significant overhead and won't give realistic timing.

- [ ] **Step 2: Open Logcat to watch for the LUT cache log**

In a separate terminal:

```bash
fvm flutter logs --device-id <device-id>
```

Or use Android Studio Logcat filtered by tag `klik.apply_style_to_jpeg`.

- [ ] **Step 3: Take three photos with the same style**

Open the camera page → tap settings → select S1 01 → close menu → tap shutter three times in a row.

**Expected log output:** one `ApplyStyleToJpeg: decoded LUT for CameraStyle.s1_01 (cache miss)` line on the FIRST capture only. Subsequent captures should NOT log because the cache is warm.

If the log fires every capture, the cache isn't working — re-check Step 2 of Task 2.

- [ ] **Step 4: Verify wall-clock subjectively**

Capture should feel snappy — under ~1.5s from shutter tap to thumbnail update. If it still feels like ~3s, check Step 5 below.

- [ ] **Step 5: Verify resolution of saved files**

Find the saved JPEGs in the gallery directory and inspect dimensions:

```bash
# On the host, pull a recent capture
adb pull /storage/emulated/0/Pictures/<app-folder>/<filename>.jpg /tmp/
file /tmp/<filename>.jpg
```

Expected: `JPEG image data, baseline, ..., 3840x2160` (or thereabouts — the plugin docs warn that actual resolution may differ if the phone doesn't have a 4K profile). Anything in the 1920-4032 range on the long edge is acceptable; values close to the sensor's native max indicate the plugin fell back, in which case the wall-clock won't have improved as much as expected.

- [ ] **Step 6: If wall-clock didn't improve, diagnose**

If `file` shows the resolution dropped but capture still takes ~3s, the bottleneck is elsewhere. Profile with timing logs at each pipeline step (`takePicture`, `decode JPEG`, `shader render`, `toByteData`, `Isolate.run`, `writeAsBytes`) to find what's actually slow. Open a follow-up issue with the timings — out of scope for this plan.

If `file` shows resolution didn't drop (plugin fell back to a higher preset), the next lever to try is `ResolutionPreset.veryHigh` (1080p) as a fallback. Update Task 1 to use `veryHigh` instead and rerun verification.

- [ ] **Step 7: No commit for this task**

This task is verification-only. If everything looks right, mark all checkboxes complete and move on.

---

## Self-review

**Spec coverage:**
- "Change 1: Capture resolution → `ultraHigh`" → covered by Task 1.
- "Change 2: Cache decoded LUT" → covered by Task 2 (field, helper, rewire, dispose adjustment).
- "developer.log on cache miss" → covered in Task 2 Step 2.
- "Manual smoke" → covered by Task 3.

**Placeholder scan:** No TBDs, no "implement later", no "similar to Task N". Code blocks are complete.

**Type consistency:** `_lutCache: Map<CameraStyle, ui.Image>`, `_loadLut(CameraStyle style) → Future<ui.Image>`, identical names used in Task 2 Step 1, Step 2, and Step 3.

**Plan tightness:** Two source-code tasks (one commit each), one verification task (no commit). Total 14 steps across 3 tasks.
