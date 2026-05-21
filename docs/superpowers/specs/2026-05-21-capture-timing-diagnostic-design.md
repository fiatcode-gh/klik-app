# Capture Timing Diagnostic Spec

**Date:** 2026-05-21
**Status:** Draft — diagnostic spike, not a feature change

## Background

Photo capture wall-clock has held at ~3s on device after four perf commits:

- `f93aadd` — drop PNG round-trip in encode path
- `06e4707` — move JPEG encode to isolate
- `9276091` / `967aa70` — preview flicker fix + zero-copy `TransferableTypedData` transfer
- `550b88a` / `8844603` — `ResolutionPreset.max` → `.ultraHigh` + decoded-LUT cache

Each fix was based on an *inferred* bottleneck. None of them shifted the wall-clock meaningfully. The previous round's lesson — verify what `.ultraHigh` actually resolves to on this hardware — is the same shape: we keep optimizing without ground truth.

## Goal

Add per-stage timing logs to the capture pipeline so the next optimization round has data instead of guesses.

## Non-goals

- Picking the next optimization. That's a follow-up brainstorming round informed by these numbers.
- Reducing capture wall-clock. This commit is instrumentation only.
- Building a permanent profiling framework. One-shot diagnostic; planned removal once we extract the data and ship a real fix.

## Scope

Instrumentation only. No behavior change. Single commit, easy to revert.

## Stages to time

In execution order:

1. `takePicture` (native plugin) — in `CameraLocalDataSource.capturePhoto`
2. File read + JPEG decode → `ui.Image` — in `ApplyStyleToJpeg`
3. LUT load (cold or cache hit) — in `ApplyStyleToJpeg._loadLut`
4. Shader render → styled `ui.Image` — in `ApplyStyleToJpeg._renderThroughShader`
5. `toByteData(rawRgba)` readback — in `ApplyStyleToJpeg`
6. `Isolate.run` JPEG encode — full round-trip including `TransferableTypedData` send + worker execution + return
7. `writeAsBytes` — in `ApplyStyleToJpeg`

Plus one ground-truth log: `width × height` of the decoded source image. This answers the journal's open question — what did `.ultraHigh` actually negotiate on this phone.

## Log format

```
developer.log(
  'stage=<name> ms=<int> [width=<n> height=<n>] [cache=<hit|miss>]',
  name: 'klik.capture_timing',
);
```

Single channel name (`klik.capture_timing`) so logcat / `flutter logs` filtering gives a clean readout. One line per stage. Integer milliseconds.

Stages produce these lines (in order):

```
stage=takePicture ms=850
stage=decodeJpeg ms=180 width=4032 height=3024
stage=loadLut ms=140 cache=miss
stage=renderShader ms=90
stage=toByteData ms=220
stage=encodeJpeg ms=1300
stage=writeBytes ms=40
```

## Implementation notes

- Use `Stopwatch()..start()` per stage; read `elapsedMilliseconds` at the stage boundary.
- The full `Isolate.run` call is treated as a single stage — we want to know what the round-trip costs, not break it open mid-isolate. (The transfer overhead and the worker encode are inseparable from the caller's perspective.)
- The `decodeJpeg` log includes width/height — this is the ground-truth on what `.ultraHigh` actually negotiated. No separate "resolution" stage.
- The `loadLut` log includes `cache=hit|miss` so the first capture's cold path is distinguishable from subsequent warm ones.
- `style == null` short-circuits `ApplyStyleToJpeg.call` early. In that case, only stage 1 (`takePicture`) logs. The pipeline-skip is itself useful data — gives us the cost of the non-styled path as a floor.

## Verification plan

1. Build release APK: `fvm flutter run --release -d <device>` (release mode — debug timings are not representative).
2. Open logcat or `fvm flutter logs --device-id <device>` filtered by `klik.capture_timing`.
3. Take five captures with the same non-null style. First should show `cache=miss` on `loadLut`; remaining four should show `cache=hit`.
4. Take one capture with `style=null` (no LUT selected). Expect only `stage=takePicture` to log.
5. Pull one captured JPEG with `adb pull`, run `file` on it, confirm dimensions match the `decodeJpeg width=… height=…` log line.
6. Capture the numbers in a follow-up spec or the next brainstorming round's notes.

## What the data will tell us

- **If `takePicture` is >1s:** native capture is the floor; nothing in Dart can fix it. Resolution lever is the only path, and `.veryHigh` is the next preset to try.
- **If `encodeJpeg` is >1s:** the Dart `image` package is the bottleneck. Either move encode to Kotlin/FFI, or accept and look elsewhere.
- **If `toByteData` is >500ms:** the GPU readback is dominating. That's harder to fix without rearchitecting the shader-on-capture approach.
- **If `decodeJpeg` width is close to sensor max (12+ MP):** `.ultraHigh` fell back to `.max`. Drop to `.veryHigh` is the next surgical try.
- **If no stage individually dominates:** total is death-by-a-thousand-cuts. Either accept current wall-clock or restructure (e.g. async return — show shutter-confirm immediately, finish encode in the background).

The follow-up spec writes itself once we see which branch we're in.

## Reversibility

Single commit. After the diagnostic round, the timing calls can be removed or kept behind a debug flag — that decision is punted to the post-data discussion.

## Files touched

- `lib/features/camera/data/datasources/camera_local_data_source.dart` — wrap `takePicture` with `Stopwatch`.
- `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart` — wrap stages 2-7 with `Stopwatch`, add width/height + cache-status log fields.

No new files. No tests (timing is a runtime observation, not a unit-testable property).
