# Async Capture Pipeline Spec

**Date:** 2026-05-21
**Status:** Draft — pending review

## Background

The capture timing diagnostic (commits `4a5f7d2 / ab590bf / c25f950 / ca6711b` plus on-device measurements) confirmed that 84% of capture wall-clock is JPEG codec work:

| Stage         | `.max` (12.6MP, 4:3) | Share of total |
|---------------|---------------------:|---------------:|
| takePicture   |                ~491ms |   11%          |
| readBytes     |                 ~11ms |   <1%          |
| **decodeJpeg**|              **~1398ms** | **30%**     |
| loadLut warm  |                  ~0ms |   <1%          |
| renderShader  |                  ~8ms |   <1%          |
| toByteData    |                ~130ms |    3%          |
| **encodeJpeg**|              **~2591ms** | **55%**     |
| writeBytes    |                 ~10ms |   <1%          |
| **Total**     |             **~4659ms** |               |

`.ultraHigh` (16:9, 8MP) cut total to ~3357ms but lost the 4:3 aspect ratio the user prefers. Resolution drop is therefore off the table. Native JPEG encode (Kotlin platform channel) was considered but the user wants to avoid native code if a viable Dart-only path exists.

This spec proposes an async-UX pipeline that decouples *perceived* capture time from *actual* processing time. The shutter returns as soon as `takePicture` completes (~500ms). Styling, saving, and gallery integration run in a background queue. The user can fire bursts without blocking.

## Goal

Make capture *feel* snappy — sub-second shutter to ready-for-next-tap — without changing the actual underlying processing pipeline. Eliminate the perceived wait while preserving every captured photo.

## Non-goals

- Reducing total per-capture processing time. Still ~4.6s end-to-end.
- Native JPEG codec work. Out of scope; can revisit later if perceived speed isn't enough.
- Persistent queue across app kill. Best-effort across app backgrounding only.
- Multi-thumbnail strip or in-app gallery view.
- Retry-on-failure logic.
- Per-capture progress percentages.

## High-level architecture

A new app-scoped **`CaptureQueue`** singleton owns a FIFO queue of in-flight captures. The camera page no longer owns this state — leaving and returning to the page does not affect in-flight work.

Per-capture lifecycle:

```
pending → styling → completed (auto-saved to DCIM/Klik)
                  → failed    (logged, discarded)
```

Data flow:

1. User taps shutter.
2. `CameraLocalDataSource.capturePhoto` runs `takePicture` (~500ms) and returns a raw JPEG path.
3. UI immediately updates the thumbnail to the raw JPEG with a "developing" overlay.
4. Capture is enqueued in `CaptureQueue`.
5. Shutter is re-enabled. User can tap again.
6. The queue's single serial worker (background, off the UI isolate where possible) picks up the next pending capture, runs the existing `ApplyStyleToJpeg`, then runs `SavePhoto` to land the styled JPEG in `DCIM/Klik`.
7. When the *latest captured* photo finishes styling, the UI swaps the thumbnail from raw to styled. Earlier captures in a burst finish silently and only become visible via the system gallery.

Memory: serial worker → at most one ~96MB RGBA buffer in flight. Safe on any reasonably-modern Android device.

## Components

### CaptureQueue (new)

- App-scoped GetIt singleton.
- Holds a FIFO `List<QueuedCapture>` plus a `Stream<CaptureQueueState>` (or equivalent — could be a `ValueListenable`) the camera page subscribes to.
- Single serial worker loop. Picks up the next `pending` capture, transitions it to `styling`, runs `ApplyStyleToJpeg` + `SavePhoto`, transitions to `completed` or `failed`.
- Exposes:
  - `enqueue(rawJpegPath, style) → captureId`
  - A stream of state updates (queue depth, latest status, per-capture state)
  - `isDeveloping(captureId)` — convenience for thumbnail block-tap logic
- Survives camera page navigation. Backgrounding: queue continues if Android lets us run; lost on app kill (accepted).

### QueuedCapture (new value type)

- `id` (uuid or monotonic counter)
- `rawJpegPath` (path in temp dir)
- `style` (`CameraStyle?`)
- `state` (`pending | styling | completed | failed`)
- `styledJpegPath?` (set on success)
- `savedAssetId?` (set after `SavePhoto` succeeds — used by Open Gallery)

### Camera page UI changes

- Shutter button: non-blocking. Returns control after `takePicture` (~500ms instead of ~4.6s).
- Thumbnail widget:
  - Shows the latest tap's raw JPEG immediately.
  - Overlays a `developing` indicator (subtle spinner + dim) while that capture is styling.
  - Swaps silently to the styled JPEG when *that specific* capture's styling completes. If a newer tap happened first, the older styled photo finishes silently.
  - Tap is **disabled while developing** — no action sheet, no toast. Visually dimmed so the disabled state is obvious.
- Top status text:
  - A single widget anchored at the top of the camera page in the existing empty area.
  - Auto-fades after ~2s.
  - Used for "Saved", "Copied", "Couldn't apply style", "Queue full", and any future transient feedback.
  - Replaces all current/future uses of `ScaffoldMessenger.showSnackBar` (durable preference: no bottom snackbars in Klik — they block the shutter and clash with the cinematic dark theme).

### Thumbnail action sheet changes

- **Remove** Save (auto-save replaces it).
- **Add** Open Gallery — opens the system gallery scoped to Klik's photos. Implementation will most likely use `open_filex` on the most recent saved photo path so the system gallery viewer lands inside Klik's album; the user navigates from there. The exact mechanism (vs. `url_launcher` with a `content://` URI, vs. native intent) is an implementation decision; the user-facing behavior is the contract.
- Keep Share, Copy.

### Auto-save integration

- After `ApplyStyleToJpeg` succeeds, `CaptureQueue`'s worker calls the existing `SavePhoto` use case (or the `GalleryLocalDataSource.savePhoto` directly) to copy the styled JPEG into `DCIM/Klik` via `photo_manager`.
- `savedAssetId` is stored on the `QueuedCapture` so Open Gallery can target the right asset.

## Failure handling

- **Style failure** (memory pressure, shader malfunction, etc.):
  - Log via `developer.log` on the existing `klik.apply_style_to_jpeg` channel.
  - Top status text "Couldn't apply style".
  - Discard the capture. The raw doesn't go to DCIM.
  - Rationale: failures should be rare; saving raw silently as a fallback would surprise the user with unstyled photos in their gallery. Revisit if failures stop being rare.

- **Save failure** (permission revoked mid-session, storage full):
  - Log.
  - Top status text "Couldn't save photo".
  - Styled JPEG stays in temp dir (user can manually re-shoot).

- **Queue full** (soft cap at 50 in-flight captures):
  - Drop the *newest* tap.
  - Top status text "Queue full".
  - Safety net only — realistic users won't hit this.

- **App backgrounded mid-queue:**
  - Best-effort. Android may keep the process alive briefly; queue resumes if it does.
  - App kill → in-flight raw stays in temp dir but is not auto-recovered. Accepted.

## Implementation notes

- `CaptureQueue` lives in a new feature directory: `lib/features/capture_queue/` (or a sibling of `camera`/`camera_settings`). Domain/data/presentation split optional — this is a small subsystem.
- The single serial worker can be a plain `async` loop reading from a `StreamController` or a `Queue<QueuedCapture>` + a "process next" trigger. No `Isolate.run` needed for orchestration; `ApplyStyleToJpeg` already handles its own internal isolate for the JPEG encode.
- State exposed via `ValueListenable<CaptureQueueState>` is the simplest fit; the camera page already uses BLoC for camera state — the queue can stay outside BLoC since its state is orthogonal to camera control. (If integrating with the existing BLoC pattern is cleaner, that's fine too — pick at plan time.)
- The thumbnail widget already exists; its state machine extends from "has photo / no photo" to include "has photo, developing" and "has photo, ready".
- Top status text is a new lightweight widget. Single instance per screen; reusable. API roughly `topStatus.showText("Saved")` with internal fade.
- Open Gallery: confirm `open_filex` works for "open photo in system gallery, user navigates to album" before committing. Fallback: `url_launcher` with a `file://` URI to the directory if `open_filex` doesn't land in a gallery context.

## Verification plan

Manual on-device verification — no unit test can verify perceived snappiness or gallery integration end-to-end.

1. Tap shutter once with a style selected. Confirm:
   - Thumbnail shows raw within ~500ms with a visible "developing" indicator.
   - Shutter button re-enables within ~500ms.
   - After ~4-5s, thumbnail swaps to styled (silent swap).
   - File appears in `DCIM/Klik` (visible in system Photos app).
2. Burst-tap shutter 5 times in ~2.5s. Confirm:
   - Each tap registers, no UI block.
   - Thumbnail shows raw of *latest* tap with developing overlay.
   - Over ~22s, all 5 styled photos accumulate in `DCIM/Klik`.
   - Thumbnail eventually settles on styled #5.
3. Tap shutter, then tap thumbnail before styling finishes. Confirm:
   - Tap is a no-op (no action sheet appears).
4. Tap shutter with style selected, wait for styled. Tap thumbnail. Confirm:
   - Action sheet shows Share / Copy / Open Gallery (no Save).
   - Open Gallery opens system gallery viewer on the Klik photo; user can navigate album from there.
5. Backgrounded mid-queue: capture 3 in burst, press home before any finish. Wait 30s. Return to app. Confirm:
   - Photos either all completed (Android kept us alive) or partial completion is logged in console.
   - No crash, no stuck thumbnail.
6. Style toggle "None" → tap shutter. Confirm:
   - Pipeline short-circuits (existing `ApplyStyleToJpeg.call` early return on null style).
   - Thumbnail shows raw immediately, no developing overlay (because no styling happens).
   - Photo auto-saves to DCIM/Klik.

## Open questions for implementation

- Exact widget hierarchy for the top status text — a single shared widget at the camera page root, or an overlay on top of the existing scaffold? Pick what's simplest at plan time.
- BLoC vs. ValueListenable for `CaptureQueue` state exposure — pick what matches existing patterns best.
- Open Gallery mechanism — confirm `open_filex` behavior on device during plan or first task.

## Reversibility

The diagnostic instrumentation from the prior plan (commits `4a5f7d2 / ab590bf / c25f950 / ca6711b`) can be removed any time. This async-pipeline change is more architectural — reverting would mean reverting the `CaptureQueue` integration. Not "easy to undo" but contained to the capture-orchestration layer and the camera-page UI.
