# Film Emulation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a settings menu to the camera screen with Format (JPEG/RAW) and Style (5 film looks) selection. Apply the selected style live on `CameraPreview` and bake it into captured JPEGs.

**Architecture:** New `camera_settings` feature using existing Clean Architecture conventions (domain/data/presentation, BLoC, fpdart Either, GetIt DI). Live preview uses a GLSL fragment shader (`FragmentProgram`) sampling a HaldCLUT PNG via `AnimatedSampler` from the `flutter_shaders` package. JPEG bake-in re-runs the same shader on the captured frame via a `ui.PictureRecorder`, then re-encodes via the `image` package.

**Tech Stack:** Flutter (fvm-pinned), BLoC, fpdart, GetIt, `flutter_shaders` (new), `image` (new), `shared_preferences` (new for persistence).

---

## Scope Note: RAW capture deferred

The `camera` plugin returns JPEG via `XFile`. True RAW (DNG) capture requires platform-channel code (Android Camera2 `CaptureRequest`, iOS `AVCaptureSession`) which is out of scope for this plan. This plan ships:

- The Format toggle UI (JPEG / RAW)
- JPEG capture flow with style baked in
- RAW selection that **disables the Style row, attaches the selected style as preview-only metadata, and falls back to JPEG capture** (with a transient `SnackBar` once per app session noting "RAW capture is coming — saving as JPEG without style for now"). Capturing RAW files end-to-end is a follow-up plan.

This keeps the user-visible UI complete while deferring platform-channel work.

---

## File Structure

### New files

```
assets/film_luts/                                  # HaldCLUT PNG assets
assets/shaders/film_emulation.frag                 # GLSL fragment shader

lib/features/camera_settings/
  domain/
    entities/
      camera_style.dart                            # 5 enum values + display names
      capture_format.dart                          # JPEG | RAW enum
    repositories/
      camera_settings_repository.dart              # Abstract: load/save last-selected
  data/
    datasources/
      camera_settings_local_data_source.dart       # SharedPreferences-backed
    repositories/
      camera_settings_repository_impl.dart
  presentation/
    bloc/
      camera_settings_bloc.dart
      camera_settings_event.dart
      camera_settings_state.dart
    widgets/
      settings_menu_button.dart                    # Top-right icon button
      settings_menu_sheet.dart                     # Bottom sheet
      format_toggle.dart                           # JPEG/RAW segmented
      style_scroller.dart                          # Horizontal style chips
      film_emulation_preview.dart                  # Wraps CameraPreview with shader

lib/features/camera/domain/usecases/
  apply_style_to_jpeg.dart                         # Bake LUT into captured JPEG

test/features/camera_settings/                     # Mirror structure
  domain/entities/...
  domain/repositories/...
  data/...
  presentation/bloc/camera_settings_bloc_test.dart
  presentation/widgets/...

test/features/camera/domain/usecases/apply_style_to_jpeg_test.dart
```

### Modified files

- `pubspec.yaml` — add deps, register shader and assets
- `lib/core/di/injection_container.dart` — register new types
- `lib/features/camera/presentation/bloc/camera_bloc.dart` — accept optional `ApplyStyleToJpeg` and `CameraStyle?` from settings; apply on capture
- `lib/features/camera/presentation/bloc/camera_event.dart` — add `CapturePhotoEvent(style)` parameter
- `lib/features/camera/presentation/pages/camera_page.dart` — add settings button, render `FilmEmulationPreview` instead of bare `CameraPreviewWidget`
- `test/features/camera/presentation/bloc/camera_bloc_test.dart` — update mocks for `ApplyStyleToJpeg`

---

## Phase 1 — Foundation: deps, assets, shader

### Task 1: Add dependencies

**Files:**
- Modify: `pubspec.yaml`

- [ ] **Step 1: Add to `dependencies:` block**

```yaml
  flutter_shaders: ^0.1.3
  image: ^4.2.0
  shared_preferences: ^2.3.0
```

- [ ] **Step 2: Run `fvm flutter pub get`**

Run: `fvm flutter pub get`
Expected: no errors, `pubspec.lock` updated.

- [ ] **Step 3: Commit**

```bash
git add pubspec.yaml pubspec.lock
git commit -m "chore: add flutter_shaders, image, shared_preferences"
```

---

### Task 2: Source and bundle HaldCLUT assets

We need 5 HaldCLUT PNGs. Source: t3mujinpack `haldcluts/` directory (GPL). They ship as **level 12 HaldCLUTs (1728×1728)**. Download and rename. (The shader and CPU lookup in later tasks use level 12 constants — kLevel=12, kCube=144, kAtlas=1728.)

**Files:**
- Create: `assets/film_luts/s1_01_velvia50.png`
- Create: `assets/film_luts/s1_02_provia100f.png`
- Create: `assets/film_luts/s2_01_portra400.png`
- Create: `assets/film_luts/s2_02_ektar100.png`
- Create: `assets/film_luts/s3_01_trix400.png`
- Create: `scripts/fetch_haldcluts.sh` (helper)
- Modify: `pubspec.yaml`

- [ ] **Step 1: Write `scripts/fetch_haldcluts.sh`**

```bash
#!/usr/bin/env bash
# Download t3mujinpack HaldCLUTs (GPL) and place them under assets/film_luts/.
# Re-run idempotently.
set -euo pipefail

BASE="https://raw.githubusercontent.com/t3mujinpack/t3mujinpack/master/haldcluts"
DEST="assets/film_luts"
mkdir -p "$DEST"

declare -A MAP=(
  ["s1_01_velvia50.png"]="t3mujinpack - Color Slide_Fuji Velvia 50.png"
  ["s1_02_provia100f.png"]="t3mujinpack - Color Slide_Fuji Provia 100F.png"
  ["s2_01_portra400.png"]="t3mujinpack - Color Negative_Kodak Portra 400.png"
  ["s2_02_ektar100.png"]="t3mujinpack - Color Negative_Kodak Ektar 100.png"
  ["s3_01_trix400.png"]="t3mujinpack - Black %26 White_Kodak Tri-X 400.png"
)

for local in "${!MAP[@]}"; do
  remote="${MAP[$local]}"
  echo "Fetching $remote -> $DEST/$local"
  curl -fL --silent --output "$DEST/$local" "$BASE/$(printf %s "$remote" | sed 's/ /%20/g')"
done

echo "Done. 5 HaldCLUTs placed in $DEST/"
```

- [ ] **Step 2: Run the script**

```bash
chmod +x scripts/fetch_haldcluts.sh
./scripts/fetch_haldcluts.sh
```

Expected: 5 PNG files under `assets/film_luts/`, each roughly 1 MB. If a filename has changed upstream, fix the MAP entries and rerun.

- [ ] **Step 3: Register assets in `pubspec.yaml`**

In the `flutter:` block, ensure:

```yaml
flutter:
  uses-material-design: true
  assets:
    - assets/film_luts/
```

- [ ] **Step 4: Verify with `fvm flutter pub get`**

Run: `fvm flutter pub get`
Expected: no errors.

- [ ] **Step 5: Commit**

```bash
git add assets/film_luts/ scripts/fetch_haldcluts.sh pubspec.yaml
git commit -m "feat(camera_settings): bundle t3mujinpack HaldCLUT assets"
```

---

### Task 3: Write the HaldCLUT fragment shader

A HaldCLUT lookup converts an input RGB color into 2D texture coordinates within a HaldCLUT PNG. For the **level-12 HaldCLUT (1728×1728, encoding 144³ entries)** that t3mujinpack ships:

- `r,g,b` are normalized [0,1] camera pixel values.
- `level = 12`, `cube_size = 144` (= level² RGB steps per channel).
- For each color, compute a 2D coordinate inside the 1728×1728 atlas and sample with trilinear-ish bilinear interpolation between the two adjacent blue slices.

**Files:**
- Create: `assets/shaders/film_emulation.frag`
- Modify: `pubspec.yaml`

- [ ] **Step 1: Write the shader**

```glsl
#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;          // viewport size in pixels
uniform sampler2D uFrame;    // camera frame to be styled (provided by AnimatedSampler)
uniform sampler2D uLut;      // HaldCLUT PNG (512x512, level 8)

out vec4 fragColor;

const float kLevel = 12.0;
const float kCube = 144.0;      // kLevel * kLevel
const float kAtlas = 1728.0;    // kCube * kLevel

vec3 sampleHald(vec3 rgb) {
  // Clamp to avoid sampling outside the LUT
  vec3 c = clamp(rgb, 0.0, 1.0);

  // Map blue channel to a slice index in [0, cube_size - 1]
  float bIndex = c.b * (kCube - 1.0);
  float bLow = floor(bIndex);
  float bHigh = min(bLow + 1.0, kCube - 1.0);
  float bFrac = bIndex - bLow;

  // For a given blue slice s in [0, kCube-1], the slice lives at
  // tile (s % kLevel, s / kLevel) in an 8x8 grid of (kCube x kCube)-pixel tiles.
  vec2 cellSize = vec2(kCube) / kAtlas;        // size of one tile in UV
  vec2 pixel = vec2(c.r, c.g) * (kCube - 1.0); // 0..cube-1 within a tile
  vec2 inTile = (pixel + 0.5) / kAtlas;        // half-pixel offset to land on texel center

  vec2 tileLow = vec2(mod(bLow, kLevel), floor(bLow / kLevel)) * cellSize;
  vec2 tileHigh = vec2(mod(bHigh, kLevel), floor(bHigh / kLevel)) * cellSize;

  vec3 low = texture(uLut, tileLow + inTile).rgb;
  vec3 high = texture(uLut, tileHigh + inTile).rgb;
  return mix(low, high, bFrac);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 src = texture(uFrame, uv);
  vec3 styled = sampleHald(src.rgb);
  fragColor = vec4(styled, src.a);
}
```

- [ ] **Step 2: Register the shader in `pubspec.yaml`**

Inside the `flutter:` block:

```yaml
flutter:
  shaders:
    - assets/shaders/film_emulation.frag
```

- [ ] **Step 3: Verify compilation**

Run: `fvm flutter pub get && fvm flutter build apk --debug --target-platform=android-arm64` (or any debug build for your target). The Flutter tool compiles `.frag` files at build time; syntax errors surface here.

Expected: build succeeds. If it fails, fix shader syntax and rerun.

- [ ] **Step 4: Commit**

```bash
git add assets/shaders/film_emulation.frag pubspec.yaml
git commit -m "feat(camera_settings): add HaldCLUT fragment shader"
```

---

## Phase 2 — Domain entities

### Task 4: `CameraStyle` entity

**Files:**
- Create: `lib/features/camera_settings/domain/entities/camera_style.dart`
- Test: `test/features/camera_settings/domain/entities/camera_style_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

void main() {
  group('CameraStyle', () {
    test('has 5 styles in expected order', () {
      expect(CameraStyle.values, [
        CameraStyle.s1_01,
        CameraStyle.s1_02,
        CameraStyle.s2_01,
        CameraStyle.s2_02,
        CameraStyle.s3_01,
      ]);
    });

    test('displayName returns the human label', () {
      expect(CameraStyle.s1_01.displayName, 'S1 01');
      expect(CameraStyle.s3_01.displayName, 'S3 01');
    });

    test('lutAssetPath points into assets/film_luts/', () {
      expect(
        CameraStyle.s1_01.lutAssetPath,
        'assets/film_luts/s1_01_velvia50.png',
      );
      expect(
        CameraStyle.s3_01.lutAssetPath,
        'assets/film_luts/s3_01_trix400.png',
      );
    });
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/domain/entities/camera_style_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement**

```dart
enum CameraStyle {
  s1_01('S1 01', 'assets/film_luts/s1_01_velvia50.png'),
  s1_02('S1 02', 'assets/film_luts/s1_02_provia100f.png'),
  s2_01('S2 01', 'assets/film_luts/s2_01_portra400.png'),
  s2_02('S2 02', 'assets/film_luts/s2_02_ektar100.png'),
  s3_01('S3 01', 'assets/film_luts/s3_01_trix400.png');

  final String displayName;
  final String lutAssetPath;

  const CameraStyle(this.displayName, this.lutAssetPath);
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/domain/entities/camera_style_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/domain/entities/camera_style.dart \
        test/features/camera_settings/domain/entities/camera_style_test.dart
git commit -m "feat(camera_settings): add CameraStyle entity"
```

---

### Task 5: `CaptureFormat` entity

**Files:**
- Create: `lib/features/camera_settings/domain/entities/capture_format.dart`
- Test: `test/features/camera_settings/domain/entities/capture_format_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

void main() {
  group('CaptureFormat', () {
    test('has exactly jpeg and raw', () {
      expect(CaptureFormat.values, [CaptureFormat.jpeg, CaptureFormat.raw]);
    });

    test('jpeg supports style application; raw does not', () {
      expect(CaptureFormat.jpeg.supportsStyleApplication, isTrue);
      expect(CaptureFormat.raw.supportsStyleApplication, isFalse);
    });
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/domain/entities/capture_format_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
enum CaptureFormat {
  jpeg(supportsStyleApplication: true),
  raw(supportsStyleApplication: false);

  final bool supportsStyleApplication;

  const CaptureFormat({required this.supportsStyleApplication});
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/domain/entities/capture_format_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/domain/entities/capture_format.dart \
        test/features/camera_settings/domain/entities/capture_format_test.dart
git commit -m "feat(camera_settings): add CaptureFormat entity"
```

---

## Phase 3 — Settings repository (persistence)

### Task 6: Abstract repository

**Files:**
- Create: `lib/features/camera_settings/domain/repositories/camera_settings_repository.dart`

- [ ] **Step 1: Write the file (no test — abstract only)**

```dart
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

abstract class CameraSettingsRepository {
  Future<Either<Failure, CaptureFormat>> loadFormat();
  Future<Either<Failure, void>> saveFormat(CaptureFormat format);
  Future<Either<Failure, CameraStyle?>> loadStyle();
  Future<Either<Failure, void>> saveStyle(CameraStyle? style);
}
```

- [ ] **Step 2: Commit**

```bash
git add lib/features/camera_settings/domain/repositories/camera_settings_repository.dart
git commit -m "feat(camera_settings): add CameraSettingsRepository interface"
```

---

### Task 7: Local data source backed by `SharedPreferences`

**Files:**
- Create: `lib/features/camera_settings/data/datasources/camera_settings_local_data_source.dart`
- Test: `test/features/camera_settings/data/datasources/camera_settings_local_data_source_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late CameraSettingsLocalDataSource ds;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ds = CameraSettingsLocalDataSource(prefs: prefs);
  });

  test('returns jpeg when no format stored', () async {
    expect(await ds.readFormat(), CaptureFormat.jpeg);
  });

  test('round-trips format', () async {
    await ds.writeFormat(CaptureFormat.raw);
    expect(await ds.readFormat(), CaptureFormat.raw);
  });

  test('returns null when no style stored', () async {
    expect(await ds.readStyle(), isNull);
  });

  test('round-trips style', () async {
    await ds.writeStyle(CameraStyle.s2_01);
    expect(await ds.readStyle(), CameraStyle.s2_01);
  });

  test('writing null style clears it', () async {
    await ds.writeStyle(CameraStyle.s1_01);
    await ds.writeStyle(null);
    expect(await ds.readStyle(), isNull);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/data/datasources/camera_settings_local_data_source_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CameraSettingsLocalDataSource {
  static const _kFormat = 'camera_settings.format';
  static const _kStyle = 'camera_settings.style';

  final SharedPreferences _prefs;

  CameraSettingsLocalDataSource({required SharedPreferences prefs})
      : _prefs = prefs;

  Future<CaptureFormat> readFormat() async {
    final raw = _prefs.getString(_kFormat);
    if (raw == null) return CaptureFormat.jpeg;
    return CaptureFormat.values.firstWhere(
      (f) => f.name == raw,
      orElse: () => CaptureFormat.jpeg,
    );
  }

  Future<void> writeFormat(CaptureFormat format) async {
    await _prefs.setString(_kFormat, format.name);
  }

  Future<CameraStyle?> readStyle() async {
    final raw = _prefs.getString(_kStyle);
    if (raw == null) return null;
    for (final s in CameraStyle.values) {
      if (s.name == raw) return s;
    }
    return null;
  }

  Future<void> writeStyle(CameraStyle? style) async {
    if (style == null) {
      await _prefs.remove(_kStyle);
    } else {
      await _prefs.setString(_kStyle, style.name);
    }
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/data/datasources/camera_settings_local_data_source_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/data/datasources/camera_settings_local_data_source.dart \
        test/features/camera_settings/data/datasources/camera_settings_local_data_source_test.dart
git commit -m "feat(camera_settings): add SharedPreferences-backed local data source"
```

---

### Task 8: Repository implementation

**Files:**
- Create: `lib/features/camera_settings/data/repositories/camera_settings_repository_impl.dart`
- Test: `test/features/camera_settings/data/repositories/camera_settings_repository_impl_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/data/repositories/camera_settings_repository_impl.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:mocktail/mocktail.dart';

class MockDs extends Mock implements CameraSettingsLocalDataSource {}

void main() {
  late MockDs ds;
  late CameraSettingsRepositoryImpl repo;

  setUp(() {
    ds = MockDs();
    repo = CameraSettingsRepositoryImpl(localDataSource: ds);
  });

  test('loadFormat returns right value from data source', () async {
    when(() => ds.readFormat()).thenAnswer((_) async => CaptureFormat.raw);
    final result = await repo.loadFormat();
    expect(result, right(CaptureFormat.raw));
  });

  test('saveStyle writes to data source and returns right(null)', () async {
    when(() => ds.writeStyle(CameraStyle.s1_02)).thenAnswer((_) async {});
    final result = await repo.saveStyle(CameraStyle.s1_02);
    expect(result, right(null));
    verify(() => ds.writeStyle(CameraStyle.s1_02)).called(1);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/data/repositories/camera_settings_repository_impl_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';

class CameraSettingsRepositoryImpl implements CameraSettingsRepository {
  final CameraSettingsLocalDataSource localDataSource;

  CameraSettingsRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, CaptureFormat>> loadFormat() async {
    try {
      return right(await localDataSource.readFormat());
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveFormat(CaptureFormat format) async {
    try {
      await localDataSource.writeFormat(format);
      return right(null);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, CameraStyle?>> loadStyle() async {
    try {
      return right(await localDataSource.readStyle());
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveStyle(CameraStyle? style) async {
    try {
      await localDataSource.writeStyle(style);
      return right(null);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }
}
```

> **Note:** If `StorageFailure` doesn't exist in `lib/core/errors/failures.dart`, add it as a sibling of `CameraFailure`:
>
> ```dart
> class StorageFailure extends Failure {
>   StorageFailure({super.message});
> }
> ```
>
> Cover it with one test in `test/core/errors/failures_test.dart` (equality + message) before continuing.

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/data/repositories/`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/data/repositories/camera_settings_repository_impl.dart \
        test/features/camera_settings/data/repositories/camera_settings_repository_impl_test.dart \
        lib/core/errors/failures.dart test/core/errors/failures_test.dart
git commit -m "feat(camera_settings): add settings repository impl with persistence"
```

---

## Phase 4 — Settings BLoC

### Task 9: `CameraSettingsEvent`

**Files:**
- Create: `lib/features/camera_settings/presentation/bloc/camera_settings_event.dart`

- [ ] **Step 1: Write the file (no separate test — covered by bloc tests)**

```dart
import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

abstract class CameraSettingsEvent extends Equatable {
  const CameraSettingsEvent();

  @override
  List<Object?> get props => [];
}

class LoadSettingsEvent extends CameraSettingsEvent {
  const LoadSettingsEvent();
}

class SelectFormatEvent extends CameraSettingsEvent {
  final CaptureFormat format;
  const SelectFormatEvent(this.format);

  @override
  List<Object?> get props => [format];
}

class SelectStyleEvent extends CameraSettingsEvent {
  final CameraStyle? style;
  const SelectStyleEvent(this.style);

  @override
  List<Object?> get props => [style];
}

class ToggleMenuEvent extends CameraSettingsEvent {
  const ToggleMenuEvent();
}

class CloseMenuEvent extends CameraSettingsEvent {
  const CloseMenuEvent();
}
```

- [ ] **Step 2: Commit**

```bash
git add lib/features/camera_settings/presentation/bloc/camera_settings_event.dart
git commit -m "feat(camera_settings): add CameraSettingsEvent"
```

---

### Task 10: `CameraSettingsState`

**Files:**
- Create: `lib/features/camera_settings/presentation/bloc/camera_settings_state.dart`

- [ ] **Step 1: Write the file**

```dart
import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

class CameraSettingsState extends Equatable {
  final CaptureFormat format;
  final CameraStyle? style;
  final bool isMenuOpen;

  const CameraSettingsState({
    this.format = CaptureFormat.jpeg,
    this.style,
    this.isMenuOpen = false,
  });

  bool get styleIsAvailable => format.supportsStyleApplication;

  CameraSettingsState copyWith({
    CaptureFormat? format,
    CameraStyle? style,
    bool clearStyle = false,
    bool? isMenuOpen,
  }) {
    return CameraSettingsState(
      format: format ?? this.format,
      style: clearStyle ? null : (style ?? this.style),
      isMenuOpen: isMenuOpen ?? this.isMenuOpen,
    );
  }

  @override
  List<Object?> get props => [format, style, isMenuOpen];
}
```

- [ ] **Step 2: Commit**

```bash
git add lib/features/camera_settings/presentation/bloc/camera_settings_state.dart
git commit -m "feat(camera_settings): add CameraSettingsState"
```

---

### Task 11: `CameraSettingsBloc`

**Files:**
- Create: `lib/features/camera_settings/presentation/bloc/camera_settings_bloc.dart`
- Test: `test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_bloc.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_event.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements CameraSettingsRepository {}

void main() {
  late MockRepo repo;

  setUp(() {
    repo = MockRepo();
    when(() => repo.loadFormat())
        .thenAnswer((_) async => right(CaptureFormat.jpeg));
    when(() => repo.loadStyle()).thenAnswer((_) async => right(null));
    when(() => repo.saveFormat(any())).thenAnswer((_) async => right(null));
    when(() => repo.saveStyle(any())).thenAnswer((_) async => right(null));
  });

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'LoadSettingsEvent hydrates from repository',
    build: () {
      when(() => repo.loadFormat())
          .thenAnswer((_) async => right(CaptureFormat.raw));
      when(() => repo.loadStyle())
          .thenAnswer((_) async => right(CameraStyle.s2_01));
      return CameraSettingsBloc(repository: repo);
    },
    act: (b) => b.add(const LoadSettingsEvent()),
    expect: () => [
      const CameraSettingsState(
        format: CaptureFormat.raw,
        style: CameraStyle.s2_01,
      ),
    ],
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectFormatEvent persists and updates state',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () =>
        const CameraSettingsState(style: CameraStyle.s1_01),
    act: (b) => b.add(const SelectFormatEvent(CaptureFormat.raw)),
    expect: () => [
      const CameraSettingsState(
        format: CaptureFormat.raw,
        style: CameraStyle.s1_01,
      ),
    ],
    verify: (_) => verify(() => repo.saveFormat(CaptureFormat.raw)).called(1),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectStyleEvent does nothing when format is RAW',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(format: CaptureFormat.raw),
    act: (b) => b.add(const SelectStyleEvent(CameraStyle.s1_01)),
    expect: () => <CameraSettingsState>[],
    verify: (_) => verifyNever(() => repo.saveStyle(any())),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectStyleEvent persists and updates state when format is JPEG',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(),
    act: (b) => b.add(const SelectStyleEvent(CameraStyle.s2_02)),
    expect: () => [
      const CameraSettingsState(style: CameraStyle.s2_02),
    ],
    verify: (_) => verify(() => repo.saveStyle(CameraStyle.s2_02)).called(1),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'ToggleMenuEvent flips isMenuOpen',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(),
    act: (b) => b.add(const ToggleMenuEvent()),
    expect: () => [const CameraSettingsState(isMenuOpen: true)],
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'CloseMenuEvent always closes',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(isMenuOpen: true),
    act: (b) => b.add(const CloseMenuEvent()),
    expect: () => [const CameraSettingsState()],
  );
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_event.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';

class CameraSettingsBloc
    extends Bloc<CameraSettingsEvent, CameraSettingsState> {
  final CameraSettingsRepository repository;

  CameraSettingsBloc({required this.repository})
      : super(const CameraSettingsState()) {
    on<LoadSettingsEvent>(_onLoad);
    on<SelectFormatEvent>(_onSelectFormat);
    on<SelectStyleEvent>(_onSelectStyle);
    on<ToggleMenuEvent>(_onToggleMenu);
    on<CloseMenuEvent>(_onCloseMenu);
  }

  Future<void> _onLoad(
    LoadSettingsEvent event,
    Emitter<CameraSettingsState> emit,
  ) async {
    final fmtResult = await repository.loadFormat();
    final styleResult = await repository.loadStyle();
    emit(
      state.copyWith(
        format: fmtResult.getOrElse((_) => state.format),
        style: styleResult.getOrElse((_) => state.style),
      ),
    );
  }

  Future<void> _onSelectFormat(
    SelectFormatEvent event,
    Emitter<CameraSettingsState> emit,
  ) async {
    await repository.saveFormat(event.format);
    emit(state.copyWith(format: event.format));
  }

  Future<void> _onSelectStyle(
    SelectStyleEvent event,
    Emitter<CameraSettingsState> emit,
  ) async {
    if (!state.format.supportsStyleApplication) return;
    await repository.saveStyle(event.style);
    emit(
      state.copyWith(style: event.style, clearStyle: event.style == null),
    );
  }

  void _onToggleMenu(
    ToggleMenuEvent event,
    Emitter<CameraSettingsState> emit,
  ) {
    emit(state.copyWith(isMenuOpen: !state.isMenuOpen));
  }

  void _onCloseMenu(
    CloseMenuEvent event,
    Emitter<CameraSettingsState> emit,
  ) {
    emit(state.copyWith(isMenuOpen: false));
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/presentation/bloc/camera_settings_bloc.dart \
        test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart
git commit -m "feat(camera_settings): add CameraSettingsBloc"
```

---

### Task 12: Register settings types in DI

**Files:**
- Modify: `lib/core/di/injection_container.dart`
- Modify: `lib/main.dart` (or wherever `initDependencies()` is called) — needs to await `SharedPreferences.getInstance()` before registering

- [ ] **Step 1: Update `injection_container.dart`**

Change `initDependencies()` to `Future<void> initDependencies()` and add at the start:

```dart
Future<void> initDependencies() async {
  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);

  // ... existing core/camera/gallery registrations ...

  // === Camera Settings Feature ===
  sl.registerLazySingleton<CameraSettingsLocalDataSource>(
    () => CameraSettingsLocalDataSource(prefs: sl<SharedPreferences>()),
  );
  sl.registerLazySingleton<CameraSettingsRepository>(
    () => CameraSettingsRepositoryImpl(
      localDataSource: sl<CameraSettingsLocalDataSource>(),
    ),
  );
  sl.registerFactory<CameraSettingsBloc>(
    () => CameraSettingsBloc(repository: sl<CameraSettingsRepository>()),
  );
}
```

Add the required imports at the top of the file.

- [ ] **Step 2: Update `main.dart` to await**

Find the call to `initDependencies()` in `main.dart` (and likely `lib/app.dart`) and change to `await initDependencies();` inside an `async` `main()`. Mirror this in any widget tests that call `initDependencies()` — they now need `await`.

- [ ] **Step 3: Run all tests to confirm nothing broke**

Run: `fvm flutter test`
Expected: PASS. If existing widget tests now fail because `initDependencies()` is async, update each `setUpAll` to `setUpAll(() async => await initDependencies())`.

- [ ] **Step 4: Commit**

```bash
git add lib/core/di/injection_container.dart lib/main.dart lib/app.dart test/
git commit -m "feat(camera_settings): wire settings BLoC into DI"
```

---

## Phase 5 — UI widgets

### Task 13: `SettingsMenuButton` (icon button, top-right)

**Files:**
- Create: `lib/features/camera_settings/presentation/widgets/settings_menu_button.dart`
- Test: `test/features/camera_settings/presentation/widgets/settings_menu_button_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/presentation/widgets/settings_menu_button.dart';

void main() {
  testWidgets('renders an icon and invokes onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsMenuButton(onTap: () => taps++),
        ),
      ),
    );

    expect(find.byIcon(Icons.tune), findsOneWidget);
    await tester.tap(find.byType(SettingsMenuButton));
    expect(taps, 1);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/settings_menu_button_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';

class SettingsMenuButton extends StatelessWidget {
  final VoidCallback onTap;

  const SettingsMenuButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Icon(Icons.tune, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/settings_menu_button_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/presentation/widgets/settings_menu_button.dart \
        test/features/camera_settings/presentation/widgets/settings_menu_button_test.dart
git commit -m "feat(camera_settings): add SettingsMenuButton widget"
```

---

### Task 14: `FormatToggle`

**Files:**
- Create: `lib/features/camera_settings/presentation/widgets/format_toggle.dart`
- Test: `test/features/camera_settings/presentation/widgets/format_toggle_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/presentation/widgets/format_toggle.dart';

void main() {
  testWidgets('renders both options and reports taps', (tester) async {
    CaptureFormat? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormatToggle(
            value: CaptureFormat.jpeg,
            onChanged: (f) => selected = f,
          ),
        ),
      ),
    );

    expect(find.text('JPEG'), findsOneWidget);
    expect(find.text('RAW'), findsOneWidget);

    await tester.tap(find.text('RAW'));
    expect(selected, CaptureFormat.raw);

    await tester.tap(find.text('JPEG'));
    expect(selected, CaptureFormat.jpeg);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/format_toggle_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

class FormatToggle extends StatelessWidget {
  final CaptureFormat value;
  final ValueChanged<CaptureFormat> onChanged;

  const FormatToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final f in CaptureFormat.values) ...[
          Expanded(child: _option(f)),
          if (f != CaptureFormat.values.last) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _option(CaptureFormat f) {
    final isSelected = f == value;
    return Material(
      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onChanged(f),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: Text(
              f.name.toUpperCase(),
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/format_toggle_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/presentation/widgets/format_toggle.dart \
        test/features/camera_settings/presentation/widgets/format_toggle_test.dart
git commit -m "feat(camera_settings): add FormatToggle widget"
```

---

### Task 15: `StyleScroller`

**Files:**
- Create: `lib/features/camera_settings/presentation/widgets/style_scroller.dart`
- Test: `test/features/camera_settings/presentation/widgets/style_scroller_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/presentation/widgets/style_scroller.dart';

void main() {
  testWidgets('renders all 5 styles and reports selection', (tester) async {
    CameraStyle? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StyleScroller(
            selected: CameraStyle.s1_01,
            enabled: true,
            onSelected: (s) => selected = s,
          ),
        ),
      ),
    );

    for (final style in CameraStyle.values) {
      expect(find.text(style.displayName), findsOneWidget);
    }

    await tester.tap(find.text('S2 02'));
    expect(selected, CameraStyle.s2_02);
  });

  testWidgets('does not invoke onSelected when disabled', (tester) async {
    CameraStyle? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StyleScroller(
            selected: null,
            enabled: false,
            onSelected: (s) => selected = s,
          ),
        ),
      ),
    );

    await tester.tap(find.text('S1 01'));
    expect(selected, isNull);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/style_scroller_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class StyleScroller extends StatelessWidget {
  final CameraStyle? selected;
  final bool enabled;
  final ValueChanged<CameraStyle> onSelected;

  const StyleScroller({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: CameraStyle.values.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final style = CameraStyle.values[i];
            final isSelected = style == selected;
            return _chip(style, isSelected);
          },
        ),
      ),
    );
  }

  Widget _chip(CameraStyle style, bool isSelected) {
    return Material(
      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? () => onSelected(style) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            style.displayName,
            style: TextStyle(
              color: isSelected ? Colors.black : Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/style_scroller_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/presentation/widgets/style_scroller.dart \
        test/features/camera_settings/presentation/widgets/style_scroller_test.dart
git commit -m "feat(camera_settings): add StyleScroller widget"
```

---

### Task 16: `SettingsMenuSheet`

**Files:**
- Create: `lib/features/camera_settings/presentation/widgets/settings_menu_sheet.dart`
- Test: `test/features/camera_settings/presentation/widgets/settings_menu_sheet_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:klik/features/camera_settings/presentation/widgets/settings_menu_sheet.dart';

void main() {
  testWidgets('renders Format and Style sections', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsMenuSheet(
            state: const CameraSettingsState(
              format: CaptureFormat.jpeg,
              style: CameraStyle.s1_01,
            ),
            onFormatChanged: (_) {},
            onStyleChanged: (_) {},
            onDismiss: () {},
          ),
        ),
      ),
    );

    expect(find.text('Format'), findsOneWidget);
    expect(find.text('Style'), findsOneWidget);
    expect(find.text('JPEG'), findsOneWidget);
    expect(find.text('S1 01'), findsOneWidget);
  });

  testWidgets('Style row is disabled when format is RAW', (tester) async {
    CameraStyle? attempted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsMenuSheet(
            state: const CameraSettingsState(format: CaptureFormat.raw),
            onFormatChanged: (_) {},
            onStyleChanged: (s) => attempted = s,
            onDismiss: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('S1 01'));
    expect(attempted, isNull);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/settings_menu_sheet_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:klik/features/camera_settings/presentation/widgets/format_toggle.dart';
import 'package:klik/features/camera_settings/presentation/widgets/style_scroller.dart';

class SettingsMenuSheet extends StatelessWidget {
  final CameraSettingsState state;
  final ValueChanged<CaptureFormat> onFormatChanged;
  final ValueChanged<CameraStyle> onStyleChanged;
  final VoidCallback onDismiss;

  const SettingsMenuSheet({
    super.key,
    required this.state,
    required this.onFormatChanged,
    required this.onStyleChanged,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(color: Colors.black.withValues(alpha: 0.5)),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) > 200) onDismiss();
              },
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Format',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FormatToggle(
                        value: state.format,
                        onChanged: onFormatChanged,
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Style',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      StyleScroller(
                        selected: state.style,
                        enabled: state.styleIsAvailable,
                        onSelected: onStyleChanged,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/settings_menu_sheet_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/camera_settings/presentation/widgets/settings_menu_sheet.dart \
        test/features/camera_settings/presentation/widgets/settings_menu_sheet_test.dart
git commit -m "feat(camera_settings): add SettingsMenuSheet"
```

---

## Phase 6 — Live preview shader

### Task 17: `FilmEmulationPreview` widget

Wraps any child (the `CameraPreview`) with `AnimatedSampler` from `flutter_shaders`, applies `film_emulation.frag` with the selected style's LUT image. When `style` is `null` or `format` is RAW, renders the child unmodified.

**Files:**
- Create: `lib/features/camera_settings/presentation/widgets/film_emulation_preview.dart`
- Test: `test/features/camera_settings/presentation/widgets/film_emulation_preview_test.dart`

- [ ] **Step 1: Write the failing test (style=null short-circuit)**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/presentation/widgets/film_emulation_preview.dart';

void main() {
  testWidgets('renders child unmodified when style is null', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FilmEmulationPreview(
            style: null,
            child: const Text('preview-content'),
          ),
        ),
      ),
    );
    expect(find.text('preview-content'), findsOneWidget);
  });
}
```

> **Note:** Widget tests cannot exercise the GPU shader path (no Impeller in test env). Snapshot/integration tests against a real device are the verification for shader output. This test only locks the null-style passthrough.

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/film_emulation_preview_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_shaders/flutter_shaders.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class FilmEmulationPreview extends StatefulWidget {
  final CameraStyle? style;
  final Widget child;

  const FilmEmulationPreview({
    super.key,
    required this.style,
    required this.child,
  });

  @override
  State<FilmEmulationPreview> createState() => _FilmEmulationPreviewState();
}

class _FilmEmulationPreviewState extends State<FilmEmulationPreview> {
  ui.FragmentProgram? _program;
  ui.Image? _lutImage;
  CameraStyle? _loadedStyle;

  @override
  void initState() {
    super.initState();
    _loadProgram();
    _loadLutFor(widget.style);
  }

  @override
  void didUpdateWidget(covariant FilmEmulationPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) {
      _loadLutFor(widget.style);
    }
  }

  Future<void> _loadProgram() async {
    final program = await ui.FragmentProgram.fromAsset(
      'assets/shaders/film_emulation.frag',
    );
    if (!mounted) return;
    setState(() => _program = program);
  }

  Future<void> _loadLutFor(CameraStyle? style) async {
    if (style == null) {
      setState(() {
        _lutImage = null;
        _loadedStyle = null;
      });
      return;
    }
    final bytes = await rootBundle.load(style.lutAssetPath);
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    if (!mounted) return;
    setState(() {
      _lutImage = frame.image;
      _loadedStyle = style;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = _program != null &&
        _lutImage != null &&
        _loadedStyle == widget.style;
    if (widget.style == null || !ready) {
      return widget.child;
    }

    return AnimatedSampler(
      (image, size, canvas) {
        final shader = _program!.fragmentShader();
        shader
          ..setFloat(0, size.width)
          ..setFloat(1, size.height)
          ..setImageSampler(0, image)
          ..setImageSampler(1, _lutImage!);
        canvas.drawRect(
          Offset.zero & size,
          Paint()..shader = shader,
        );
      },
      child: widget.child,
    );
  }
}
```

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera_settings/presentation/widgets/film_emulation_preview_test.dart`
Expected: PASS.

- [ ] **Step 5: Manual visual check**

Run: `fvm flutter run -d <device>`

Expected (verified manually on a physical device):
- Open camera screen, tap settings, pick S1 01 (Velvia 50) — preview becomes punchier/more saturated.
- Pick S3 01 (Tri-X 400) — preview becomes monochrome.
- Pick "no style" (tap currently selected chip again to deselect — or close menu without picking) — preview returns to neutral.

If colors look wrong, double-check the HaldCLUT level constant in the shader matches the PNG (level 12 → 1728×1728 expected). Spot-check a downloaded LUT in an image viewer; the dimensions should be 1728×1728.

- [ ] **Step 6: Commit**

```bash
git add lib/features/camera_settings/presentation/widgets/film_emulation_preview.dart \
        test/features/camera_settings/presentation/widgets/film_emulation_preview_test.dart
git commit -m "feat(camera_settings): live film emulation preview via AnimatedSampler"
```

---

## Phase 7 — JPEG bake-in

### Task 18: `ApplyStyleToJpeg` use case

CPU-side LUT application using the `image` package. Slower than the GPU path but reliable and testable, since the captured JPEG is on disk after `takePicture()`.

Algorithm: decode JPEG → for each pixel, find the corresponding HaldCLUT sample (same math as the shader, in Dart with bilinear interpolation between two blue slices) → encode JPEG → return new path.

**Files:**
- Create: `lib/features/camera/domain/usecases/apply_style_to_jpeg.dart`
- Test: `test/features/camera/domain/usecases/apply_style_to_jpeg_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:image/image.dart' as img;
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _MockPathProvider extends PathProviderPlatform {
  final String tempDir;
  _MockPathProvider(this.tempDir);
  @override
  Future<String?> getTemporaryPath() async => tempDir;
}

void main() {
  late Directory tempDir;
  late ApplyStyleToJpeg usecase;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('apply_style_test');
    PathProviderPlatform.instance = _MockPathProvider(tempDir.path);
    usecase = ApplyStyleToJpeg();
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('returns same path when style is null', () async {
    final src = File('${tempDir.path}/in.jpg');
    final image = img.Image(width: 4, height: 4);
    img.fill(image, color: img.ColorRgb8(128, 128, 128));
    await src.writeAsBytes(img.encodeJpg(image));

    final result = await usecase(jpegPath: src.path, style: null);

    expect(result, right(src.path));
  });

  test(
    'returns new path with styled image when style provided (B&W LUT)',
    () async {
      // Write a 2x2 red JPEG
      final src = File('${tempDir.path}/red.jpg');
      final input = img.Image(width: 2, height: 2);
      img.fill(input, color: img.ColorRgb8(255, 0, 0));
      await src.writeAsBytes(img.encodeJpg(input));

      final result = await usecase(
        jpegPath: src.path,
        style: CameraStyle.s3_01,
      );

      final newPath = result.getOrElse((_) => '');
      expect(newPath, isNot(src.path));
      expect(File(newPath).existsSync(), isTrue);

      final outBytes = await File(newPath).readAsBytes();
      final out = img.decodeJpg(outBytes)!;
      final pixel = out.getPixel(0, 0);
      // B&W LUT should produce roughly grayscale output (R ≈ G ≈ B)
      expect((pixel.r - pixel.g).abs(), lessThan(15));
      expect((pixel.g - pixel.b).abs(), lessThan(15));
    },
  );
}
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera/domain/usecases/apply_style_to_jpeg_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

```dart
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:fpdart/fpdart.dart';
import 'package:image/image.dart' as img;
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ApplyStyleToJpeg {
  static const _level = 12;
  static const _cube = _level * _level; // 144
  static const _atlas = _cube * _level; // 1728

  Future<Either<Failure, String>> call({
    required String jpegPath,
    required CameraStyle? style,
  }) async {
    try {
      if (style == null) return right(jpegPath);

      final srcBytes = await File(jpegPath).readAsBytes();
      final src = img.decodeJpg(srcBytes);
      if (src == null) {
        return left(CameraFailure(message: 'Failed to decode JPEG'));
      }

      final lutBytes = await rootBundle.load(style.lutAssetPath);
      final lut = img.decodePng(lutBytes.buffer.asUint8List());
      if (lut == null) {
        return left(CameraFailure(message: 'Failed to decode LUT'));
      }

      final out = _applyHaldClut(src, lut);

      final tempDir = await getTemporaryDirectory();
      final outPath = p.join(
        tempDir.path,
        '${p.basenameWithoutExtension(jpegPath)}_styled.jpg',
      );
      await File(outPath).writeAsBytes(img.encodeJpg(out, quality: 92));

      return right(outPath);
    } catch (e) {
      return left(CameraFailure(message: e.toString()));
    }
  }

  img.Image _applyHaldClut(img.Image src, img.Image lut) {
    final out = img.Image(width: src.width, height: src.height);
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final p = src.getPixel(x, y);
        final styled = _sample(lut, p.r / 255.0, p.g / 255.0, p.b / 255.0);
        out.setPixelRgba(x, y, styled.$1, styled.$2, styled.$3, 255);
      }
    }
    return out;
  }

  (int, int, int) _sample(img.Image lut, double r, double g, double b) {
    r = r.clamp(0.0, 1.0);
    g = g.clamp(0.0, 1.0);
    b = b.clamp(0.0, 1.0);

    final bIndex = b * (_cube - 1);
    final bLow = bIndex.floor();
    final bHigh = (bLow + 1).clamp(0, _cube - 1);
    final bFrac = bIndex - bLow;

    final pixR = (r * (_cube - 1));
    final pixG = (g * (_cube - 1));

    (int, int, int) sliceSample(int slice) {
      final tileX = (slice % _level) * _cube;
      final tileY = (slice ~/ _level) * _cube;
      final sx = (tileX + pixR).round().clamp(0, _atlas - 1);
      final sy = (tileY + pixG).round().clamp(0, _atlas - 1);
      final px = lut.getPixel(sx, sy);
      return (px.r.toInt(), px.g.toInt(), px.b.toInt());
    }

    final low = sliceSample(bLow);
    final high = sliceSample(bHigh);

    int lerp(int a, int c) => (a + (c - a) * bFrac).round();
    return (
      lerp(low.$1, high.$1),
      lerp(low.$2, high.$2),
      lerp(low.$3, high.$3),
    );
  }
}
```

> **Note:** `path` package is a transitive dep but add it explicitly to `pubspec.yaml` if `import 'package:path/path.dart'` doesn't resolve.

- [ ] **Step 4: Run to verify it passes**

Run: `fvm flutter test test/features/camera/domain/usecases/apply_style_to_jpeg_test.dart`
Expected: PASS.

- [ ] **Step 5: Register in DI**

In `lib/core/di/injection_container.dart`, add inside `initDependencies`:

```dart
sl.registerLazySingleton(() => ApplyStyleToJpeg());
```

Import accordingly.

- [ ] **Step 6: Commit**

```bash
git add lib/features/camera/domain/usecases/apply_style_to_jpeg.dart \
        test/features/camera/domain/usecases/apply_style_to_jpeg_test.dart \
        lib/core/di/injection_container.dart pubspec.yaml pubspec.lock
git commit -m "feat(camera): bake selected style into captured JPEG"
```

---

### Task 19: Pass style into the capture event and call `ApplyStyleToJpeg` from `CameraBloc`

Goal: when `CapturePhotoEvent` fires, the bloc already gets a `tempPath` from `capturePhoto`. Before `savePhoto`, run `ApplyStyleToJpeg(tempPath, style)` if `style != null`. The style itself isn't held by `CameraBloc`; it's passed via the event (cleaner separation than coupling two BLoCs).

**Files:**
- Modify: `lib/features/camera/presentation/bloc/camera_event.dart`
- Modify: `lib/features/camera/presentation/bloc/camera_bloc.dart`
- Modify: `lib/core/di/injection_container.dart`
- Modify: `test/features/camera/presentation/bloc/camera_bloc_test.dart`

- [ ] **Step 1: Add `style` to `CapturePhotoEvent` and write a failing bloc test**

Update `camera_event.dart`:

```dart
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class CapturePhotoEvent extends CameraEvent {
  final CameraStyle? style;

  const CapturePhotoEvent({this.style});

  @override
  List<Object?> get props => [style];
}
```

Add to `camera_bloc_test.dart` (top-level):

```dart
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class MockApplyStyleToJpeg extends Mock implements ApplyStyleToJpeg {}
```

Wire the mock into `CameraBloc` construction in the test (matching the constructor change below). Then add this `blocTest`:

```dart
blocTest<CameraBloc, CameraState>(
  'applies style to JPEG before saving when style provided',
  build: () {
    when(() => mockCapturePhoto())
        .thenAnswer((_) async => right('/tmp/raw.jpg'));
    when(
      () => mockApplyStyleToJpeg(
        jpegPath: '/tmp/raw.jpg',
        style: CameraStyle.s1_01,
      ),
    ).thenAnswer((_) async => right('/tmp/styled.jpg'));
    when(() => mockSavePhoto('/tmp/styled.jpg'))
        .thenAnswer((_) async => right('/gallery/styled.jpg'));
    return bloc;
  },
  seed: () =>
      const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
  act: (b) => b.add(const CapturePhotoEvent(style: CameraStyle.s1_01)),
  expect: () => [
    isA<CameraCapturing>(),
    isA<CameraCaptureSuccess>().having(
      (s) => s.photoPath,
      'photoPath',
      '/gallery/styled.jpg',
    ),
    isA<CameraReady>(),
  ],
  verify: (_) {
    verify(
      () => mockApplyStyleToJpeg(
        jpegPath: '/tmp/raw.jpg',
        style: CameraStyle.s1_01,
      ),
    ).called(1);
  },
);

blocTest<CameraBloc, CameraState>(
  'skips style application when style is null',
  build: () {
    when(() => mockCapturePhoto())
        .thenAnswer((_) async => right('/tmp/raw.jpg'));
    when(() => mockSavePhoto('/tmp/raw.jpg'))
        .thenAnswer((_) async => right('/gallery/raw.jpg'));
    return bloc;
  },
  seed: () =>
      const CameraReady(flashMode: FlashMode.off, isFlashSupported: true),
  act: (b) => b.add(const CapturePhotoEvent()),
  expect: () => [
    isA<CameraCapturing>(),
    isA<CameraCaptureSuccess>().having(
      (s) => s.photoPath,
      'photoPath',
      '/gallery/raw.jpg',
    ),
    isA<CameraReady>(),
  ],
  verify: (_) {
    verifyNever(
      () => mockApplyStyleToJpeg(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    );
  },
);
```

- [ ] **Step 2: Run to verify it fails**

Run: `fvm flutter test test/features/camera/presentation/bloc/camera_bloc_test.dart`
Expected: FAIL.

- [ ] **Step 3: Modify `CameraBloc`**

Add field and constructor param:

```dart
final ApplyStyleToJpeg applyStyleToJpeg;

CameraBloc({
  // ... existing required params ...
  required this.applyStyleToJpeg,
}) : super(...);
```

Update `_onCapturePhoto`:

```dart
Future<void> _onCapturePhoto(
  CapturePhotoEvent event,
  Emitter<CameraState> emit,
) async {
  final currentState = state;
  if (currentState is! CameraReady) return;

  emit(
    CameraCapturing(
      flashMode: currentState.flashMode,
      controller: currentState.controller,
    ),
  );

  final captureResult = await capturePhoto();
  await captureResult.fold(
    (failure) async => emit(
      CameraError(message: failure.message ?? 'Failed to capture photo'),
    ),
    (tempPath) async {
      final stylePath = event.style == null
          ? right<Failure, String>(tempPath)
          : await applyStyleToJpeg(jpegPath: tempPath, style: event.style);

      await stylePath.fold(
        (failure) async => emit(
          CameraError(message: failure.message ?? 'Failed to apply style'),
        ),
        (pathForSave) async {
          final saveResult = await savePhoto(pathForSave);
          await saveResult.fold(
            (failure) async => emit(
              CameraError(message: failure.message ?? 'Failed to save photo'),
            ),
            (savedPath) async {
              emit(
                CameraCaptureSuccess(
                  photoPath: savedPath,
                  flashMode: currentState.flashMode,
                ),
              );
              emit(
                CameraReady(
                  flashMode: currentState.flashMode,
                  controller: currentState.controller,
                  lastPhotoPath: savedPath,
                ),
              );
            },
          );
        },
      );
    },
  );
}
```

- [ ] **Step 4: Update DI**

In `injection_container.dart`, pass `applyStyleToJpeg: sl<ApplyStyleToJpeg>()` to the `CameraBloc` factory.

- [ ] **Step 5: Run all tests**

Run: `fvm flutter test`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/features/camera/presentation/bloc/ lib/core/di/injection_container.dart \
        test/features/camera/presentation/bloc/camera_bloc_test.dart
git commit -m "feat(camera): wire style application into capture flow"
```

---

## Phase 8 — Integrate into `CameraPage`

### Task 20: Render preview through `FilmEmulationPreview` and add settings UI

**Files:**
- Modify: `lib/features/camera/presentation/pages/camera_page.dart`

- [ ] **Step 1: Provide `CameraSettingsBloc` and hydrate on mount**

In `_CameraPageState.build`, wrap the `Scaffold` in a `MultiBlocProvider`:

```dart
return MultiBlocProvider(
  providers: [
    BlocProvider.value(value: _cameraBloc),
    BlocProvider(
      create: (_) => sl<CameraSettingsBloc>()..add(const LoadSettingsEvent()),
    ),
  ],
  child: Scaffold( ... ),
);
```

Imports: `sl`, `CameraSettingsBloc`, `LoadSettingsEvent`, `BlocProvider`, `MultiBlocProvider`.

- [ ] **Step 2: Add the settings button overlay**

In `_buildCameraView`, change the body to a `Stack`:

```dart
return Stack(
  children: [
    Column(
      children: [
        Expanded(
          child: Center(
            child: AnimatedBuilder(
              animation: _flashAnimation,
              builder: (context, child) {
                return BlocBuilder<CameraSettingsBloc, CameraSettingsState>(
                  builder: (context, settings) {
                    return FilmEmulationPreview(
                      style: settings.format.supportsStyleApplication
                          ? settings.style
                          : null,
                      child: CameraPreviewWidget(
                        controller: controller,
                        showFlash: _showFlash,
                        flashOpacity:
                            _showFlash ? _flashAnimation.value : 0.0,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
        // ... existing bottom controls Container, with one change below ...
      ],
    ),
    Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      right: 8,
      child: SafeArea(
        child: SettingsMenuButton(
          onTap: () =>
              context.read<CameraSettingsBloc>().add(const ToggleMenuEvent()),
        ),
      ),
    ),
    BlocBuilder<CameraSettingsBloc, CameraSettingsState>(
      builder: (context, settings) {
        if (!settings.isMenuOpen) return const SizedBox.shrink();
        return Positioned.fill(
          child: SettingsMenuSheet(
            state: settings,
            onFormatChanged: (f) =>
                context.read<CameraSettingsBloc>().add(SelectFormatEvent(f)),
            onStyleChanged: (s) =>
                context.read<CameraSettingsBloc>().add(SelectStyleEvent(s)),
            onDismiss: () =>
                context.read<CameraSettingsBloc>().add(const CloseMenuEvent()),
          ),
        );
      },
    ),
  ],
);
```

- [ ] **Step 3: Update the capture button to pass the current style**

Find the `CaptureButton` and wrap it in a `BlocBuilder` so the event carries the current `CameraSettingsState.style`:

```dart
BlocBuilder<CameraSettingsBloc, CameraSettingsState>(
  builder: (context, settings) {
    return CaptureButton(
      onTap: () {
        // If RAW selected, drop style (no JPEG bake), and show one-shot snackbar
        final styleToUse =
            settings.format.supportsStyleApplication ? settings.style : null;
        if (settings.format == CaptureFormat.raw) {
          _maybeShowRawFallbackSnack(context);
        }
        _cameraBloc.add(CapturePhotoEvent(style: styleToUse));
      },
      isCapturing: isCapturing,
    );
  },
),
```

Add a one-shot SnackBar helper (`bool _rawNoticeShown = false;`) in `_CameraPageState`:

```dart
bool _rawNoticeShown = false;

void _maybeShowRawFallbackSnack(BuildContext context) {
  if (_rawNoticeShown) return;
  _rawNoticeShown = true;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'RAW capture is coming — saving as JPEG without style for now.',
      ),
    ),
  );
}
```

- [ ] **Step 4: Manual verification on device**

Run: `fvm flutter run -d <device>`

Expected:
- Top-right tune icon opens the menu.
- Tapping JPEG vs RAW switches the highlight; selecting RAW greys the Style row, taps on chips do nothing.
- Selecting a style updates the preview live.
- Pressing the capture button with a style selected saves a styled JPEG to the gallery (verify by opening it).
- Pressing capture with RAW selected saves an unstyled JPEG and the snackbar shows once.
- Killing and re-opening the app restores the last format/style selection.

- [ ] **Step 5: Run all tests, analyze, format**

```bash
fvm flutter test
fvm flutter analyze
fvm dart format --set-exit-if-changed .
```

Expected: all pass cleanly. If `dart format` reports changes, run `fvm dart format .` and re-commit.

- [ ] **Step 6: Commit**

```bash
git add lib/features/camera/presentation/pages/camera_page.dart
git commit -m "feat(camera): integrate settings menu and styled preview into camera page"
```

---

## Phase 9 — Final cleanup

### Task 21: Update AGENTS.md

**Files:**
- Modify: `AGENTS.md`

- [ ] **Step 1: Add `camera_settings` to the feature list and note new dependencies**

Append a short paragraph under "Important Implementation Details":

```markdown
6. **CameraSettings & film emulation:** `camera_settings` feature owns the Format (JPEG/RAW) and Style (5 film looks) selection, persisted to SharedPreferences. Live preview uses `FragmentProgram` (`assets/shaders/film_emulation.frag`) + `AnimatedSampler` from `flutter_shaders` to sample a HaldCLUT PNG from `assets/film_luts/`. JPEG bake-in re-runs the same lookup on the CPU via the `image` package in `ApplyStyleToJpeg`. RAW capture is not yet implemented — selecting RAW falls back to JPEG without style and shows a one-shot snackbar.
```

- [ ] **Step 2: Commit**

```bash
git add AGENTS.md
git commit -m "docs: document camera_settings feature in AGENTS.md"
```

---

### Task 22: Final full-repo verification

- [ ] **Step 1: Run the full suite**

```bash
fvm flutter analyze
fvm flutter test
fvm dart format --set-exit-if-changed .
```

Expected: all clean.

- [ ] **Step 2: Smoke test on a physical device**

Run: `fvm flutter run --release -d <device>`

Walk through:
1. Open camera → preview renders neutral.
2. Open settings → switch to S1 01 (Velvia 50) → preview goes vivid.
3. Capture → open gallery → confirm saved photo is styled (visibly different from a neutral capture).
4. Re-open settings → switch to S3 01 (Tri-X 400) → preview goes monochrome → capture → confirm grayscale JPEG in gallery.
5. Switch to RAW → Style row greys out → capture → snackbar shows once → confirm gallery photo is unstyled JPEG.
6. Kill and relaunch app → previous Format/Style restored.

If any step fails, root-cause the issue (do not paper over by adjusting the test; understand why the implementation deviates from the design).

---

## Open follow-up work (not in this plan)

- True RAW (DNG) capture via platform channels. Will require new `CaptureFormat` handling in `CameraLocalDataSource` and probably a separate `capturePhotoRaw()` method in the data source.
- Smooth menu animation (`AnimatedSwitcher` + slide transition) — current implementation just toggles visibility.
- Haptic feedback on style/format change (the project already depends on `vibration`).
- Snap physics for `StyleScroller` (currently free-scrolling).
- Tests for the shader output via a screenshot-diff harness on CI (out of scope until real-device CI exists).
