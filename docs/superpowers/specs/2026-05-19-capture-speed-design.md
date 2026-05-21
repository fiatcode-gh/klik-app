# Capture Speed Optimization — Design Spec

> Date: 2026-05-19
> Status: Approved for implementation

---

## Overview

Capture wall-clock is currently ~3 seconds at `ResolutionPreset.max`. Two surgical changes cut it to ~1.0-1.5s without adding native code:

1. Reduce capture resolution from `max` (sensor max, 12-48MP) to `ultraHigh` (~4K, ~8MP).
2. Cache the decoded LUT `ui.Image` in `ApplyStyleToJpeg` so subsequent captures don't re-decode the same PNG.

This is a tactical perf change. Architecture, file structure, and BLoC contracts are unchanged.

---

## Why not Kotlin / FFI / `flutter_image_compress`

Considered and rejected during brainstorming:

- **Kotlin platform channel** for native JPEG encode: would save ~500-800ms but adds platform code, MethodChannel serialization overhead of ~100-200ms for a 48MB RGBA buffer, and Android-only iOS work to follow. Net wall-clock at `max` resolution would still be ~2-2.5s — not transformative.
- **`flutter_image_compress`**: operates on already-encoded image bytes (`Uint8List` JPEG/PNG or file path). Our shader output is raw RGBA from `toByteData(rawRgba)` — the package's API doesn't accept raw buffers. Using it would require a PNG round-trip that's strictly slower than the current Dart-in-isolate encode.
- **`dart:ffi` to libjpeg-turbo**: would be fast but introduces C/C++ build complexity (NDK setup, shared library compilation, JNI maintenance). Not worth the burden for the marginal gain over a Kotlin MethodChannel, and even that wasn't worth it vs the resolution lever.

The resolution lever cuts wall-clock by ~3× because it scales **every** downstream step proportionally (decode, render, encode). The native-encode lever cuts only one step. Compounding wins are better than single wins.

---

## Definitions

### `ResolutionPreset.ultraHigh`

Per `camera_platform_interface ^2.12.0`: *"~2160p"* (3840×2160 ≈ 8MP). Documented caveat: *"A preset is treated as a target resolution, and exact values are not guaranteed. Platform implementations may fall back to a higher or lower resolution if a specific preset is not available."* On phones without a 4K capture profile, the plugin may fall back to a different resolution — could be higher, could be lower.

### LUT cache

A `Map<CameraStyle, ui.Image>` private field on the `ApplyStyleToJpeg` singleton. First lookup for a style decodes and inserts; subsequent lookups return the cached `ui.Image` directly. Cache is bounded by `CameraStyle.values.length` (5 entries), so no memory pressure. No eviction — the cache lives for the singleton's lifetime, which is the app process lifetime.

---

## Architecture

### File-level changes

#### `lib/features/camera/data/datasources/camera_local_data_source.dart`

Find the `CameraController` construction (around line 67):

```dart
_controller = CameraController(
  backCamera,
  ResolutionPreset.max,
  enableAudio: false,
  imageFormatGroup: ImageFormatGroup.jpeg,
);
```

Change `ResolutionPreset.max` → `ResolutionPreset.ultraHigh`. Single-line change.

No other file in the data source needs modification.

#### `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart`

Add a private `Map<CameraStyle, ui.Image>` field to the class:

```dart
class ApplyStyleToJpeg {
  static const _shaderAsset = 'assets/shaders/film_emulation.frag';

  ui.FragmentProgram? _program;
  final Map<CameraStyle, ui.Image> _lutCache = {};

  // ...
}
```

Add a private `_loadLut(CameraStyle style)` helper:

```dart
Future<ui.Image> _loadLut(CameraStyle style) async {
  final cached = _lutCache[style];
  if (cached != null) return cached;
  final bytes = await rootBundle.load(style.lutAssetPath);
  final image = await _decodeImage(bytes.buffer.asUint8List());
  _lutCache[style] = image;
  return image;
}
```

In `call(...)`, replace the inline LUT decode block:

```dart
final lutByteData = await rootBundle.load(style.lutAssetPath);
final lutImage = await _decodeImage(lutByteData.buffer.asUint8List());
try {
  // ... render through shader, encode, etc.
} finally {
  lutImage.dispose();
}
```

with:

```dart
final lutImage = await _loadLut(style);
try {
  // ... render through shader, encode, etc.
}
// no finally for lutImage — cache owns it
```

The other ui.Images (`srcImage`, `styled`) and the `picture` still get disposed in their respective `finally` blocks. Only the LUT moves to cache ownership.

### Data flow (unchanged)

```
CameraPreview → BLoC → CapturePhotoEvent(style)
    ↓
CameraBloc._onCapturePhoto
    ↓
ApplyStyleToJpeg.call(jpegPath, style)
    ↓
read JPEG → ui.Image (decode)
    ↓
_loadLut(style) → cached ui.Image  ←── NEW: cached after first call per style
    ↓
_renderThroughShader → styled ui.Image
    ↓
toByteData(rawRgba) → Uint8List
    ↓
Isolate.run(_encodeJpegFromRgba) → JPEG bytes
    ↓
write file → return path
```

### State management (unchanged)

`CameraSettingsBloc` and `CameraBloc` are untouched.

---

## Testing

### Resolution change

No unit test is meaningful here — the `ResolutionPreset` is passed to a native plugin and the actual resolution depends on the phone. Verification is manual:

- Build and install the app.
- Capture a photo.
- Inspect the saved file's dimensions (`identify` or a file-manager that shows EXIF).
- Confirm dimensions are around 3840×2160 (or whatever the phone's nearest 4K profile is).

### LUT cache

Skip a formal unit test — mocking `rootBundle.load` is invasive for a 3-line cache. Instead, add a `developer.log` call inside `_loadLut` on cache miss (right after the `rootBundle.load`) so cache effectiveness is observable during a manual session:

```dart
developer.log(
  'ApplyStyleToJpeg: decoded LUT for $style (cache miss)',
  name: 'klik.apply_style_to_jpeg',
);
```

Verification: open Logcat / Flutter run, take three photos with the same style, confirm the log fires only once for that style.

### Manual smoke

After implementing, verify:
1. Photo capture still produces a styled JPEG.
2. Photo dimensions match the new resolution (~3840×2160 on most devices).
3. First-capture-after-app-start is slightly slower than subsequent captures (LUT cache cold then warm).
4. Wall-clock is noticeably faster — target ~1-1.5s.

---

## Expected wall-clock breakdown

```
takePicture at .ultraHigh (8MP):    600-1000ms
decode JPEG to ui.Image:            100-200ms
_loadLut (cached after first):      <5ms (cold first call: 100-200ms)
shader render:                      50-100ms
toByteData rawRgba:                 15-40ms (RGBA buffer ~32MB)
Isolate.run JPEG encode q88:        200-400ms
file I/O:                           30-80ms
─────────────────────────────────────────────────
total (warm cache):                 ~1000-1825ms
total (cold cache, first capture):  ~1100-2025ms
```

Realistic real-world target: **~1.2-1.5s on mid-range Android**.

---

## Open Questions (resolved)

| Question | Resolution |
|----------|------------|
| Native code? | No. Resolution lever delivers the same wall-clock win without platform code. |
| Which resolution? | `ultraHigh` (4K, 8MP). Sweet spot of quality and speed. |
| User-selectable quality setting? | Out of scope (YAGNI). Revisit if a future requirement appears. |
| LUT cache eviction policy? | None needed. Bounded by 5 entries; lives for app lifetime. |

---

## Follow-up work (not in this spec)

- If `ResolutionPreset.ultraHigh` falls back to `max` on the user's specific phone, wall-clock won't change. Mitigation: add a manual resolution-cap fallback to `veryHigh` (1080p) if profiling shows the phone doesn't support 4K.
- If wall-clock target is still not met after this change, the next levers are: (a) write a Kotlin platform channel for JPEG encode, (b) explore alternative camera plugins (`camerawesome`, etc.).
- Add `ResolutionPreset` to the settings menu as user-selectable.
- Progress indicator during capture (perceived UX) — independent of wall-clock.
