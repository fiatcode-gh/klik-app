# "Original" (no filter) as a first-class, default-selected style chip + reshape shutter button

This spec bundles two small, adjacent UI changes in the camera screen:

1. Add an "Original" chip to the style scroller and make it the visible default (primary change).
2. Reshape the shutter button from an 80×80 circle into a wider rounded rectangle whose corner radius matches the viewfinder (secondary change).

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

## Out of scope

- Persisted-queue-on-app-kill recovery (separate open TODO in journal `2026_05_21`).
- Any change to which film emulations are offered.
- Reordering, grouping, or renaming the existing LUT chips.
- Visual changes to the flash button or gallery thumbnail button — only the shutter is reshaped.
