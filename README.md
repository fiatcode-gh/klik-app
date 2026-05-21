# klik

A camera app inspired by point-and-shoot cameras — simple to use without unnecessary features or bloat, capturing photos without the post-processing usually bundled with phone camera apps.

## Features

- **Photo capture** with haptic feedback (vibration)
- **Flash toggle** — off, on, auto — with hardware support detection
- **Last photo preview** — thumbnail in the viewfinder, no full gallery to navigate
- **Save, share, copy-to-clipboard** via bottom sheet actions

## Architecture

- **Stack:** Flutter · BLoC · Clean Architecture · DDD · GetIt · fpdart
- **Feature-based layout:**
  - `camera/` — capture, flash toggle, preview
  - `gallery/` (domain/data only) — SavePhoto, SharePhoto, CopyPhotoToClipboard
  - `core/` — DI, theme, errors, services

## Getting Started

### Requirements

- Flutter 3.41.6 / Dart 3.11.4 (pinned via `.fvmrc`)
- Android SDK with `CAMERA`, `WRITE_EXTERNAL_STORAGE`, `READ_MEDIA_IMAGES` permissions
- iOS: not yet configured (Info.plist permissions pending)

### Run

```bash
fvm flutter pub get
fvm flutter run
```

### Commands

| Task | Command |
|------|---------|
| Tests | `flutter test` |
| Analyze | `flutter analyze` |
| Format | `dart format .` |

## Dependencies

| Package | Version | Role |
|---------|---------|------|
| `flutter_bloc` | ^9.1.1 | State management |
| `fpdart` | ^1.2.0 | Functional error handling (Either) |
| `get_it` | ^8.0.3 | Dependency injection |
| `camera` | ^0.12.0+1 | Camera access |
| `photo_manager` | ^3.9.0 | Photo library access |
| `vibration` | ^3.1.8 | Haptic feedback |
| `share_plus` | ^12.0.2 | Share functionality |
| `google_fonts` | ^6.2.1 | Typography (Bebas Neue, Source Sans 3) |

## What's not implemented

- Video recording
- Zoom
- Front camera toggle
- iOS permissions configuration