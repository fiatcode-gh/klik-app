# Film Emulation & Format Switch — Design Spec

> Date: 2026-05-19
> Status: Approved for implementation

---

## Overview

Add real-time film emulation preview and JPEG/RAW format selection to the Klik camera app. Film looks are sourced from open HaldCLUT files (t3mujinpack, GPL) applied via FragmentProgram GLSL shader. JPEG captures bake in the selected style; RAW captures are untouched with style used only for preview metadata.

---

## Definitions

### Style System

| Style ID | Source Film | Look |
|----------|-------------|------|
| S1 01 | Fuji Velvia 50 | Vivid slide — punchy saturation, high contrast, warm highlights |
| S1 02 | Fuji Provia 100F | Natural slide — balanced, slightly warm, fine gradation |
| S2 01 | Kodak Portra 400 | Warm portrait — soft, flattering skin tones, muted saturation |
| S2 02 | Kodak Ektar 100 | Rich negative — vivid but natural, fine grain, strong saturation |
| S3 01 | Kodak Tri-X 400 | Classic B&W — high contrast, iconic grain, monochrome |

### Format Options

- **JPEG** (default) — style baked into saved file
- **RAW** — file untouched; style preview only; Style UI becomes unavailable

---

## UI Design

### Trigger

- Top-right flat button (no label, icon only)
- Tapping opens the settings menu

### Settings Menu

- Dark translucent background (blur + dark scrim)
- Modal bottom sheet behavior with rounded top corners
- Two rows of settings:

```
┌──────────────────────────────────────┐
│ Format                               │
│ [JPEG]                 [RAW]          │
│                                      │
│ Style                                │
│ [S1 01] [S1 02] [S2 01] [S2 02] ...  │
└──────────────────────────────────────┘
```

### Format Row

- Two toggle buttons: JPEG / RAW
- Active state: filled / highlighted
- JPEG is default; RAW selection immediately disables Style row

### Style Row

- Horizontal scroll with snap physics
- Each style chip: label (e.g. "S1 01"), optional active indicator
- Scroll position preserved per session
- Disabled state when RAW is selected (greyed, non-interactive)

### Menu Dismiss

- Tap outside the menu
- Tap on Format button to toggle
- Swipe down gesture

---

## Architecture

### Feature: `camera_settings`
New feature module under `lib/features/camera_settings/`.

```
lib/features/camera_settings/
  ├── data/
  │   └── datasources/
  │       └── style_lut_data_source.dart   # Loads HaldCLUT assets
  │   └── models/
  │       └── style_model.dart
  │   └── repositories/
  │       └── style_repository_impl.dart
  ├── domain/
  │   ├── entities/
  │   │   └── camera_style.dart            # S1 01, S1 02, etc.
  │   └── repositories/
  │       └── style_repository.dart         # Abstract
  └── presentation/
      ├── bloc/
      │   ├── camera_settings_bloc.dart
      │   ├── camera_settings_event.dart
      │   └── camera_settings_state.dart
      ├── widgets/
      │   ├── settings_menu_button.dart     # Top-right flat button
      │   ├── settings_menu_sheet.dart      # Bottom sheet with menu
      │   ├── format_toggle.dart            # JPEG/RAW toggle
      │   └── style_scroller.dart           # Horizontal style chips
      └── shaders/
          └── film_emulation.frag           # GLSL HaldCLUT shader
```

### HaldCLUT Assets

Located in `assets/film_luts/`:
```
assets/
  └── film_luts/
      ├── s1_01_velvia50.png    # 512x512 HaldCLUT PNG
      ├── s1_02_provia100f.png
      ├── s2_01_portra400.png
      ├── s2_02_ektar100.png
      └── s3_01_trix400.png
```

> **Note:** HaldCLUT files must be generated from t3mujinpack source PNGs. Asset generation script at `scripts/generate_haldclut_assets.sh`.

### GLSL Shader (FragmentProgram)

The shader samples a HaldCLUT PNG as a 3D LUT:
- Input: camera frame pixel (RGB)
- HaldCLUT lookup: convert RGB → 2D texture coordinates
- Output: film-styled color

Shader is selected at runtime based on active style.

### State Management

`CameraSettingsBloc` holds:
- `selectedFormat`: `ImageFormat.jpeg` | `ImageFormat.raw`
- `selectedStyle`: `CameraStyle` (nullable; null = no style / neutral)
- `availableStyles`: `List<CameraStyle>` (all 5, filtered by format)
- `isMenuOpen`: `bool`

Events: `SelectFormat`, `SelectStyle`, `ToggleMenu`, `CloseMenu`

---

## Data Flow

### Live Preview

```
CameraPreview
  → ImageFilter.shader (FragmentProgram + HaldCLUT)
  → Display
```

Frame passes through shader → HaldCLUT sampled in GLSL → styled frame rendered.

### JPEG Capture with Style

```
CameraCapture
  → Raw image bytes
  → Decode to image
  → Apply HaldCLUT shader (same as preview)
  → Encode to JPEG
  → Save to gallery
```

### RAW Capture

```
CameraCapture (RAW)
  → Save RAW file untouched
  → Tag metadata with selected style name
```

No processing pipeline; style only used for preview and metadata.

---

## Implementation Phases

### Phase 1 — Scaffold & Shader
- [ ] Add `camera_settings` feature directory structure
- [ ] Add HaldCLUT PNG assets to `assets/film_luts/`
- [ ] Write GLSL fragment shader for HaldCLUT sampling
- [ ] Register `FragmentProgram` for the shader
- [ ] Create `CameraSettingsBloc` with format/style state
- [ ] Wire state into `CameraBloc` or as sibling BLoC

### Phase 2 — UI
- [ ] `SettingsMenuButton` (top-right flat button)
- [ ] `SettingsMenuSheet` (bottom sheet with blur scrim)
- [ ] `FormatToggle` (JPEG/RAW)
- [ ] `StyleScroller` (horizontal chips)
- [ ] RAW disables Style scroller interaction

### Phase 3 — Capture Integration
- [ ] Apply shader during JPEG capture pipeline
- [ ] Tag RAW metadata with style name
- [ ] Confirm preview matches captured output

### Phase 4 — Polish
- [ ] Style preset persistence (remember last selection on app restart)
- [ ] Haptic feedback on style/format change
- [ ] Menu animation (fade + slide)

---

## Dependencies

- `FragmentProgram` — Flutter's built-in GLSL shader support (Impeller)
- `image` package — for decoding/encoding images in the capture pipeline
- `path_provider` — for temp file during JPEG processing
- No new packages required for core implementation

---

## Open Questions (resolved)

| Question | Resolution |
|----------|------------|
| Which 5 films to bundle | Velvia 50, Provia 100F, Portra 400, Ektar 100, Tri-X 400 |
| GPL compatibility | No concerns; app is GPL-licensed |
| JPEG baking approach | Decode → apply shader → re-encode; acceptable |

---

## See Also

- [Film Emulation Research](./film-emulation-research.md) — full context on HaldCLUT sources and alternatives
- [t3mujinpack](https://github.com/t3mujinpack/t3mujinpack) — source HaldCLUTs (GPL)
- Flutter `FragmentProgram` documentation for shader integration