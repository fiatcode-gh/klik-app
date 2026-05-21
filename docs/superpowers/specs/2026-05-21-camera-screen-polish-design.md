# Camera screen polish: "Original" style chip, reshaped shutter, developing-progress status

This spec bundles small, adjacent camera-screen changes:

1. Add an "Original" chip to the style scroller and make it the visible default.
2. Reshape the shutter button from an 80×80 circle into a wider rounded rectangle whose corner radius matches the viewfinder.
3. Surface in-flight develop progress in the existing top status text ("Developing…" / "Developing N photos…").
4. Inline the status text into the page flow (drop the floating capsule, reposition between viewfinder and controls), add a 1s minimum sticky-visible floor, and flatten the shutter button to a solid color.

---

## Part 1 — "Original" chip

## Problem

The camera settings menu shows a horizontal chip scroller (`StyleScroller`) listing the five film-emulation LUTs (`S1 01` … `S3 01`). The domain model already encodes "no filter applied" as `CameraStyle?` with `null` meaning *no LUT* — `FilmEmulationPreview`, `ApplyStyleToJpeg`, and the persistence layer all branch on `null`. First-launch defaults to `null` because no value is written to `SharedPreferences`.

The gap is in the UI:

1. `StyleScroller` iterates `CameraStyle.values` only. There is no chip that represents the null state, so the user cannot return to "no filter" once a style is picked.
2. On first launch the scroller shows no highlighted chip — the "default" state is invisible.

## Goal

Make the unfiltered state explicit and selectable in the UI, and make it the visible default on first launch, *without* changing the domain model (the `null` semantics stay).

## Non-goals

- No change to the `CameraStyle` enum (no `none` sentinel).
- No change to the LUT pipeline, preview shader, or JPEG processor.
- No migration of stored preferences (the stored representation of "no filter" is already the absence of a key).
- No change to the format-vs-style availability rules — when the format doesn't support styles, the scroller stays dimmed exactly as today.

## Design

### UI

`StyleScroller` (`lib/features/camera_settings/presentation/widgets/style_scroller.dart`) gains a synthetic leading chip labeled **`Original`** at index 0. The remaining indices render `CameraStyle.values` as today.

- The "Original" chip is highlighted (white background, black text) when `selected == null`; the LUT chips stay highlighted when `selected == style`.
- The chip uses the same `Material` / `InkWell` / padding / radius as the existing chips — no new visual primitive.
- Tapping "Original" emits the new null selection.

### Callback widening

The selection callback widens from `ValueChanged<CameraStyle>` to `ValueChanged<CameraStyle?>` along the path:

- `StyleScroller.onSelected`
- `SettingsMenuDropdown.onStyleChanged`
- `CameraPage._buildCameraView` callsite (line 287–288)

### Event + bloc

`SelectStyleEvent.style` (`camera_settings_event.dart:25`) becomes `CameraStyle?`. The bloc's `_onSelectStyle` already calls `repository.saveStyle(event.style)`, and `saveStyle(null)` is already implemented (it removes the key). The state update needs to thread `null` correctly through `CameraSettingsState.copyWith`, which already exposes a `clearStyle: true` flag:

```dart
emit(
  event.style == null
      ? state.copyWith(clearStyle: true)
      : state.copyWith(style: event.style),
);
```

No other bloc paths change.

### Persistence

`CameraSettingsLocalDataSource.writeStyle(null)` already removes the key (`camera_settings_local_data_source.dart:57`). `readStyle()` returns `right(null)` when the key is absent. No data-layer changes.

### Default-on-first-launch

Already true at the data layer (`readStyle` returns `null` when unset). The only visible change is that the "Original" chip is now highlighted, surfacing the previously-invisible default.

## Architecture impact

```
StyleScroller          ── onSelected: ValueChanged<CameraStyle?>
SettingsMenuDropdown   ── onStyleChanged: ValueChanged<CameraStyle?>
camera_page.dart       ── SelectStyleEvent(s)            // s is now nullable
SelectStyleEvent       ── final CameraStyle? style
CameraSettingsBloc     ── threads null via copyWith(clearStyle: true)
repository.saveStyle   ── unchanged (already accepts null)
data source            ── unchanged (already removes key on null)
FilmEmulationPreview   ── unchanged (already short-circuits on null)
ApplyStyleToJpeg       ── unchanged (already short-circuits on null)
```

## Testing

- **`style_scroller_test.dart` (new or extend existing):**
  - Renders an "Original" chip at index 0.
  - "Original" chip is highlighted when `selected == null`; LUT chips are highlighted when `selected == matching style`.
  - Tapping "Original" invokes `onSelected(null)`; tapping a LUT chip invokes `onSelected(thatStyle)`.
  - When `enabled == false`, taps do not fire.
- **`camera_settings_bloc_test.dart`:**
  - Emitting `SelectStyleEvent(null)` after a non-null style results in state with `style == null` and persists via `saveStyle(null)`.
  - Existing non-null selection cases continue to work.
- **`camera_settings_event_test.dart`** (if it exists) / equality:
  - `SelectStyleEvent(null) == SelectStyleEvent(null)` (Equatable props handle null already).
- **Manual smoke:**
  - Fresh install → menu open → "Original" chip is highlighted, preview is unprocessed.
  - Pick a LUT → preview shows LUT → tap "Original" → preview returns to unprocessed, prefs key is gone.
  - Switch format to one without style support → scroller dims (existing behavior), "Original" chip dims with the rest.

## Risk / tradeoffs

- **Callback nullability ripple.** Three call sites widen to `ValueChanged<CameraStyle?>`. Small, mechanical.
- **Why not add `CameraStyle.none` to the enum?** That moves the "no LUT" branch from a clean nullability boundary into a `style.lutAssetPath` sentinel string (or a getter that returns null), and every consumer that reads `lutAssetPath` must still null-check. The current `CameraStyle?` shape is honest — `null` means "absent", and the LUT-loading code already treats it that way. Adding a sentinel would be a rename, not a simplification.

---

## Part 2 — Shutter button reshape

### Goal

Make the shutter button a wider rounded rectangle (instead of a perfect circle) whose corner radius matches the viewfinder's, tying the two primary surfaces visually.

### Current

- `CaptureButton` (`lib/features/camera/presentation/widgets/capture_button.dart:54-58`): `Container(width: 80, height: 80, decoration: CinematicDecorations.captureButtonGradient())`.
- `CinematicDecorations.captureButtonGradient()` (`lib/core/theme/cinematic_decorations.dart:95-121`): `BoxShape.circle` with a radial amber gradient and two box shadows.
- Viewfinder corner radius: `CameraPreviewWidget.borderRadius` defaults to `16.0`.

### Change

- `CaptureButton`: `width: 112, height: 72` (was 80×80) — a bit wider, slightly shorter, still comfortably tappable (≥48dp on both axes).
- `CinematicDecorations.captureButtonGradient()`: drop `shape: BoxShape.circle`, add `borderRadius: BorderRadius.circular(16)`. Radial gradient and shadows stay as-is.
- Pulse + capturing-scale animations (`Transform.scale`) stay — they apply to whatever shape we give them.

The decoration helper has one consumer (`CaptureButton`), so editing it in place keeps the change tight. If a circular variant is ever needed again, we can introduce a parameter then — not now (YAGNI).

### Testing

- **Widget test:** existing `capture_button` tests (if any) continue to pass; if there are none, this change is small enough that the manual smoke covers it.
- **Manual smoke:**
  - Shutter renders as a rounded rectangle, 112 wide × 72 tall, corners visually matching the viewfinder.
  - Idle pulse animation still runs.
  - Tap shrinks the button (0.85×) during capture, then restores.
  - Bottom row stays balanced — flash button, shutter, gallery thumbnail still distributed via `spaceEvenly` without crowding.

### Risk / tradeoffs

- The `captureButtonGradient()` name no longer hints at a circle; that was already implicit (the method just returned a decoration), so the name still reads fine.
- 112 wide is the proposed dimension — if it feels too crowded against the flash/gallery buttons in practice, we tune it during the manual smoke step, not as a spec revision.

---

## Part 3 — Developing-progress in top status text

### Goal

While the capture queue has work in flight, show a sustained "developing" message in the existing top status text. The message disappears silently when the queue drains. Errors (style-apply / save) continue to interrupt the sustained message as transient toasts and then fall back to it.

### Current

- `TopStatusController` (`lib/core/widgets/top_status_text.dart`) holds a single `ValueNotifier<String?>`. `show(text, duration)` sets the message and schedules a 2s auto-clear. Every `show()` cancels the previous timer.
- Existing consumers: camera-init error (`camera_page.dart:86`), style-apply failure (`capture_queue.dart:102`), save failure (`capture_queue.dart:114`). All transient.
- `CaptureQueue` already holds `_state: ValueNotifier<CaptureQueueState>` exposing in-flight captures and per-capture `QueuedCaptureState`.

### Design

#### Two-layer status (sticky + transient)

`TopStatusController` becomes two-layered:

- `_sticky: ValueNotifier<String?>` — sustained background status, no auto-clear.
- `_transient: ValueNotifier<String?>` — the existing toast, auto-cleared after `duration`.
- Effective public `message` notifier exposes `_transient.value ?? _sticky.value`. When the transient clears, the sticky re-surfaces automatically.

API surface:

```dart
void show(String text, {Duration duration = defaultDuration});  // existing — transient
void setSticky(String? text);                                    // new — sticky
```

`show()` keeps current semantics; existing callers do not change.

Implementation note: the simplest shape is to keep one outward `ValueNotifier<String?> message` that gets recomputed whenever either layer changes — both layers internally call a `_recompute()` that sets `message.value = _transient ?? _sticky`. Avoids exposing layering to the widget.

#### Driving sticky from CaptureQueue

`CaptureQueue` already has `_topStatusController` injected. Add a private `_updateDevelopingStatus()` called after every state mutation (`enqueue` and `_transition`):

```dart
void _updateDevelopingStatus() {
  final inFlight = _state.value.captures
      .where((c) =>
          c.state == QueuedCaptureState.pending ||
          c.state == QueuedCaptureState.styling)
      .length;
  if (inFlight == 0) {
    _topStatusController.setSticky(null);
  } else if (inFlight == 1) {
    _topStatusController.setSticky('Developing…');
  } else {
    _topStatusController.setSticky('Developing $inFlight photos…');
  }
}
```

In-flight count counts `pending` + `styling`. `completed` and `failed` are terminal and don't contribute. (Note: `completed` captures stay in `_state.captures` but don't affect the count — current code never prunes them, which is fine for this feature.)

#### Error interruption — already works

Errors fire `_topStatusController.show("Couldn't apply style")` / `"Couldn't save photo"`. With the two-layer model, the transient layer wins for 2s, then naturally falls back to the sticky "Developing N photos…" if the queue still has work, or to empty if it's drained.

### Architecture impact

```
TopStatusController  ── adds setSticky(String?); message notifier becomes derived
CaptureQueue         ── calls _updateDevelopingStatus() after enqueue + each _transition
TopStatusText widget ── unchanged (still listens to controller.message)
camera_page.dart     ── unchanged
existing show() callers ── unchanged
```

### Testing

- **`top_status_text_test.dart` (new or extend existing):**
  - `setSticky('A')` → `message.value == 'A'`.
  - `setSticky('A')` then `show('B')` → `message == 'B'` immediately; after `duration`, `message == 'A'`.
  - `setSticky(null)` while transient active → transient still shows; after clear, `message == null`.
  - `show('B')` then `setSticky('A')` while transient still active → `message == 'B'` until transient clears, then `'A'`.
- **`capture_queue_test.dart`:**
  - Enqueue one capture → sticky becomes "Developing…". Process completes → sticky becomes `null`.
  - Enqueue 3 in quick succession → sticky becomes "Developing 3 photos…", then "Developing 2 photos…", "Developing…", `null` as each completes.
  - Style failure on a single-capture queue → sticky was "Developing…", transient shows "Couldn't apply style", capture transitions to `failed`, sticky becomes `null`. (failed is terminal, so in-flight drops to 0.)
- **Manual smoke:**
  - Shoot one → "Developing…" appears at top, disappears when saved. Thumbnail updates.
  - Shoot three fast → "Developing 3 photos…" → counts down as each finishes → disappears.
  - Force a style-apply failure (if a debug hook exists) → transient error shows for 2s, then the developing message is back (if more in flight) or gone (if not).

### Risk / tradeoffs

- **Polling vs reactive.** `_updateDevelopingStatus()` is called imperatively from CaptureQueue at every state mutation — same places that already mutate `_state`. Could alternatively listen to `_state` and recompute, but listening to your own notifier from inside a class that owns it is awkward; imperative calls are simpler and the call sites are few (one in `enqueue`, one in `_transition`).
- **"Developing…" vs other languages.** Hardcoded English string, matching the existing error strings in the same file. i18n is out of scope and would be a separate sweep across all status strings.
- **Sticky stuck on app backgrounding mid-capture.** If the OS kills the app while styling is happening, the sticky message is lost with the rest of process state — no leakage, just resets to empty on next launch. Aligns with the existing persistent-queue-on-kill TODO.

---

## Part 4 — Inline status, 1s minimum visibility, flat shutter

After the initial three parts landed, the camera screen still had three issues:

- The status text floats over the viewfinder as a dark pill — visually disconnected from the page.
- A capture with no filter applied processes so fast that "Developing…" appears for a split second and barely registers.
- The radial-gradient shutter, while in line with the original cinematic theme, feels overdesigned alongside the simpler chip + status row.

### 4a — Strip the floating capsule from `TopStatusText`

In `lib/core/widgets/top_status_text.dart`, the `TopStatusText` widget currently wraps the message text in a dark-pill `Container` (black 75% alpha, 16px border-radius, horizontal margin 24, vertical margin 8, padding 16×8). Replace the container with the text directly — same `AnimatedSwitcher` fade-in/out, same white 14pt text style — so it reads as inline page content, not a floating bubble.

### 4b — Reposition the status text inline in `camera_page.dart`

Drop the `Positioned(top: safeArea + 64, …)` overlay at the top of the Stack. Insert `TopStatusText` instead as a sibling in the main `Column`, between the viewfinder `Expanded` and the bottom controls `Container`. Wrap it in a fixed `SizedBox(height: 32)` so the layout doesn't jitter when the message appears or disappears (the widget collapses to `SizedBox.shrink()` when null).

### 4c — 1-second minimum sticky-visible floor in `TopStatusController`

For unfiltered captures the queue drains in well under a second, so the sticky message flickers on and off before the user can read it. Enforce a minimum visible duration:

- When sticky transitions `null → text`, record `_stickyShownAt = DateTime.now()`.
- When `setSticky(null)` is called, compute `elapsed = now − _stickyShownAt`. If `elapsed >= 1s`, clear immediately. If `elapsed < 1s`, schedule a `Timer` for the remaining time; the actual `_sticky = null` + `_recompute()` happens when the timer fires.
- A subsequent `setSticky(non-null)` while a deferred clear is pending cancels the timer.
- Transitions between non-null values (`"Developing…"` → `"Developing 2 photos…"`) do NOT reset the clock — the visible block is continuous.
- `dispose()` cancels the pending-clear timer alongside the existing transient timer.

`defaultDuration` and the transient `show()` path stay unchanged. The transient layer continues to win over the sticky layer when active.

### 4d — Flat shutter

In `lib/core/theme/cinematic_decorations.dart`, replace the shutter's `RadialGradient` + amber-glow + drop-shadow with a flat `AppColors.primary` fill. Keep the rounded-rectangle shape (`BorderRadius.circular(16)`) and the existing dimensions (112×72) from Task 4. Drop both `boxShadow` entries — flat means flat.

### Test impact

- `TopStatusController` test "setSticky(null) with no transient clears the message" must change: the immediate-clear assertion becomes a deferred-clear assertion. Add a new test confirming that the message stays visible until the 1s floor elapses, then clears automatically. Add a test that a non-null `setSticky` cancels the pending clear timer.
- `CaptureQueue` tests are unaffected — the queue still calls `setSticky(null)` immediately on drain; the deferral is controller-side.
- No new widget tests for the inline placement; the `Positioned` removal is mechanical and covered by manual smoke.
- No tests for the flat-shutter visual change.

### Out of scope (for Part 4)

- Re-introducing a subtle elevation shadow on the flat shutter. If the user wants depth back after seeing it flat, that's a follow-up.
- Configurable minimum-visibility duration. Hardcode 1s as a private constant.
- Pulse-animation tweaks for the flat shutter.

---

## Out of scope

- Persisted-queue-on-app-kill recovery (separate open TODO in journal `2026_05_21`).
- Any change to which film emulations are offered.
- Reordering, grouping, or renaming the existing LUT chips.
- Visual changes to the flash button or gallery thumbnail button — only the shutter is reshaped.
- Success toast when the queue drains (explicitly declined — the silent disappearance is the success signal).
- Pruning `completed` captures from `CaptureQueueState` — separate concern; doesn't affect the developing-count semantics either way.
- Internationalisation of status strings.
