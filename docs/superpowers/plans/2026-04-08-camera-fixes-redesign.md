# Camera Fixes + UI Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix photo saving, fix stretched viewfinder, remove bottom nav in favor of gallery button on camera page, and eliminate permission denied on launch.

**Architecture:** Camera captures a temp file, then saves through PhotoManager to register in MediaStore. Camera page becomes the single root page with flash/shutter/gallery bottom bar. Gallery thumbnail on camera page shows last captured photo. Gallery opens as a pushed route.

**Tech Stack:** Flutter, flutter_bloc, photo_manager, get_it, camera, dartz

---

### Task 1: Fix photo saving — simplify capturePhoto and create SavePhoto use case

**Files:**
- Modify: `lib/features/camera/data/datasources/camera_local_data_source.dart:139-163`
- Create: `lib/features/gallery/domain/usecases/save_photo.dart`
- Modify: `lib/features/gallery/domain/repositories/gallery_repository.dart`
- Modify: `lib/features/gallery/data/repositories/gallery_repository_impl.dart`
- Modify: `lib/core/di/injection_container.dart`
- Test: `test/features/gallery/domain/usecases/save_photo_test.dart`

- [ ] **Step 1: Write the failing test for SavePhoto use case**

Create `test/features/gallery/domain/usecases/save_photo_test.dart`:

```dart
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late SavePhoto savePhoto;
  late MockGalleryRepository mockRepository;

  setUp(() {
    mockRepository = MockGalleryRepository();
    savePhoto = SavePhoto(mockRepository);
  });

  test('should save photo through repository', () async {
    when(() => mockRepository.savePhoto('/tmp/photo.jpg'))
        .thenAnswer((_) async => const Right('/saved/photo.jpg'));

    final result = await savePhoto('/tmp/photo.jpg');

    expect(result, const Right<Failure, String>('/saved/photo.jpg'));
    verify(() => mockRepository.savePhoto('/tmp/photo.jpg')).called(1);
  });

  test('should return failure when save fails', () async {
    when(() => mockRepository.savePhoto('/tmp/photo.jpg'))
        .thenAnswer((_) async => const Left(StorageFailure(message: 'Save failed')));

    final result = await savePhoto('/tmp/photo.jpg');

    expect(result, const Left<Failure, String>(StorageFailure(message: 'Save failed')));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/gallery/domain/usecases/save_photo_test.dart`
Expected: Compilation error — `SavePhoto` class and `savePhoto` method on `GalleryRepository` don't exist yet.

- [ ] **Step 3: Add `savePhoto` to GalleryRepository interface**

In `lib/features/gallery/domain/repositories/gallery_repository.dart`, add after `refreshPhotos`:

```dart
  Future<Either<Failure, String>> savePhoto(String sourcePath);
```

- [ ] **Step 4: Create SavePhoto use case**

Create `lib/features/gallery/domain/usecases/save_photo.dart`:

```dart
import 'package:dartz/dartz.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';

class SavePhoto {
  final GalleryRepository repository;

  SavePhoto(this.repository);

  Future<Either<Failure, String>> call(String sourcePath) {
    return repository.savePhoto(sourcePath);
  }
}
```

- [ ] **Step 5: Add `savePhoto` to GalleryRepositoryImpl**

In `lib/features/gallery/data/repositories/gallery_repository_impl.dart`, add after `refreshPhotos`:

```dart
  @override
  Future<Either<Failure, String>> savePhoto(String sourcePath) async {
    return localDataSource.savePhoto(sourcePath);
  }
```

- [ ] **Step 6: Simplify capturePhoto in CameraLocalDataSource**

Replace lines 139-163 in `lib/features/camera/data/datasources/camera_local_data_source.dart` — remove FileUtils usage, just return the temp file path:

```dart
  Future<Either<Failure, String>> capturePhoto() async {
    try {
      if (_controller == null || !_controller!.value.isInitialized) {
        return const Left(CameraFailure(message: 'Camera not initialized'));
      }

      final XFile image = await _controller!.takePicture();
      return Right(image.path);
    } on CameraException catch (e) {
      return Left(
        CameraFailure(message: e.description ?? 'Failed to capture photo'),
      );
    } catch (e) {
      return Left(CameraFailure(message: e.toString()));
    }
  }
```

- [ ] **Step 7: Remove unused FileUtils import from camera_local_data_source.dart**

Remove this import line:
```dart
import 'package:klik/core/utils/file_utils.dart';
```

- [ ] **Step 8: Register SavePhoto in DI container**

In `lib/core/di/injection_container.dart`, add the import and registration. Add after the `GetPhotos` import:

```dart
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
```

Add after the `DeletePhotos` registration (line 77):

```dart
  sl.registerLazySingleton(() => SavePhoto(sl<GalleryRepository>()));
```

- [ ] **Step 9: Run test to verify it passes**

Run: `flutter test test/features/gallery/domain/usecases/save_photo_test.dart`
Expected: PASS (2 tests)

- [ ] **Step 10: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 11: Commit**

```bash
git add lib/features/gallery/domain/usecases/save_photo.dart \
  lib/features/gallery/domain/repositories/gallery_repository.dart \
  lib/features/gallery/data/repositories/gallery_repository_impl.dart \
  lib/features/camera/data/datasources/camera_local_data_source.dart \
  lib/core/di/injection_container.dart \
  test/features/gallery/domain/usecases/save_photo_test.dart
git commit -m "feat(gallery): add SavePhoto use case and simplify capturePhoto"
```

---

### Task 2: Wire save into CameraBloc capture flow

**Files:**
- Modify: `lib/features/camera/presentation/bloc/camera_bloc.dart`
- Modify: `lib/features/camera/presentation/bloc/camera_state.dart`
- Modify: `test/features/camera/presentation/bloc/camera_bloc_test.dart`
- Modify: `lib/core/di/injection_container.dart`

- [ ] **Step 1: Write the failing test — capture should call savePhoto and include lastPhotoPath**

In `test/features/camera/presentation/bloc/camera_bloc_test.dart`, add the `SavePhoto` mock and update the capture test.

Add import:
```dart
import 'package:klik/features/gallery/domain/usecases/save_photo.dart'
    as usecase;
```

Add mock class:
```dart
class MockSavePhoto extends Mock implements usecase.SavePhoto {}
```

Add to setUp:
```dart
    mockSavePhoto = MockSavePhoto();
```

Add `late MockSavePhoto mockSavePhoto;` to the declarations.

Update CameraBloc construction in setUp to include `savePhoto: mockSavePhoto`.

Replace the existing capture success test with:

```dart
    blocTest<CameraBloc, CameraState>(
      'should capture, save to gallery, and return to CameraReady with lastPhotoPath',
      build: () {
        when(() => mockCapturePhoto())
            .thenAnswer((_) async => const Right('/tmp/photo.jpg'));
        when(() => mockSavePhoto('/tmp/photo.jpg'))
            .thenAnswer((_) async => const Right('/saved/photo.jpg'));
        return bloc;
      },
      seed: () => const CameraReady(flashMode: FlashMode.off),
      act: (bloc) => bloc.add(const CapturePhotoEvent()),
      expect: () => [
        const CameraCapturing(flashMode: FlashMode.off),
        const CameraCaptureSuccess(
          photoPath: '/saved/photo.jpg',
          flashMode: FlashMode.off,
        ),
        const CameraReady(flashMode: FlashMode.off, lastPhotoPath: '/saved/photo.jpg'),
      ],
    );
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/camera/presentation/bloc/camera_bloc_test.dart`
Expected: Compilation error — `savePhoto` not a parameter of CameraBloc, `lastPhotoPath` not a field on CameraReady.

- [ ] **Step 3: Add `lastPhotoPath` to CameraReady state**

In `lib/features/camera/presentation/bloc/camera_state.dart`, update `CameraReady`:

```dart
class CameraReady extends CameraState {
  final FlashMode flashMode;
  final bool isFlashSupported;
  final CameraController? controller;
  final String? lastPhotoPath;

  const CameraReady({
    required this.flashMode,
    this.isFlashSupported = true,
    this.controller,
    this.lastPhotoPath,
  });

  CameraReady copyWith({
    FlashMode? flashMode,
    bool? isFlashSupported,
    CameraController? controller,
    String? lastPhotoPath,
  }) {
    return CameraReady(
      flashMode: flashMode ?? this.flashMode,
      isFlashSupported: isFlashSupported ?? this.isFlashSupported,
      controller: controller ?? this.controller,
      lastPhotoPath: lastPhotoPath ?? this.lastPhotoPath,
    );
  }

  @override
  List<Object?> get props => [flashMode, isFlashSupported, lastPhotoPath];
}
```

- [ ] **Step 4: Add savePhoto dependency to CameraBloc and wire into capture flow**

In `lib/features/camera/presentation/bloc/camera_bloc.dart`:

Add import:
```dart
import 'package:klik/features/gallery/domain/usecases/save_photo.dart'
    as usecase;
```

Add field and constructor parameter:
```dart
  final usecase.SavePhoto savePhoto;
```

Add `required this.savePhoto,` to the constructor.

Replace `_onCapturePhoto` method:

```dart
  Future<void> _onCapturePhoto(
    CapturePhotoEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    emit(CameraCapturing(
      flashMode: currentState.flashMode,
      controller: currentState.controller,
    ));

    final captureResult = await capturePhoto();

    await captureResult.fold(
      (failure) async => emit(
        CameraError(message: failure.message ?? 'Failed to capture photo'),
      ),
      (tempPath) async {
        final saveResult = await savePhoto(tempPath);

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
            emit(CameraReady(
              flashMode: currentState.flashMode,
              controller: currentState.controller,
              lastPhotoPath: savedPath,
            ));
          },
        );
      },
    );
  }
```

- [ ] **Step 5: Register SavePhoto in CameraBloc DI**

In `lib/core/di/injection_container.dart`, update the CameraBloc registration to add the import and parameter:

Add import:
```dart
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
```

Update CameraBloc registration:
```dart
  sl.registerLazySingleton<CameraBloc>(
    () => CameraBloc(
      initializeCamera: sl<InitializeCamera>(),
      capturePhoto: sl<CapturePhoto>(),
      setFlashMode: sl<SetFlashMode>(),
      disposeCamera: sl<DisposeCamera>(),
      controllerProvider: sl<CameraControllerProvider>(),
      savePhoto: sl<SavePhoto>(),
    ),
  );
```

- [ ] **Step 6: Run test to verify it passes**

Run: `flutter test test/features/camera/presentation/bloc/camera_bloc_test.dart`
Expected: All tests pass

- [ ] **Step 7: Run all tests**

Run: `flutter test`
Expected: All tests pass (widget_test may need DI update — fix if needed)

- [ ] **Step 8: Commit**

```bash
git add lib/features/camera/presentation/bloc/camera_bloc.dart \
  lib/features/camera/presentation/bloc/camera_state.dart \
  lib/core/di/injection_container.dart \
  test/features/camera/presentation/bloc/camera_bloc_test.dart
git commit -m "feat(camera): wire SavePhoto into capture flow with lastPhotoPath"
```

---

### Task 3: Fix stretched viewfinder

**Files:**
- Modify: `lib/features/camera/presentation/widgets/camera_preview_widget.dart`

- [ ] **Step 1: Replace AspectRatio with FittedBox + ClipRect**

Replace entire build method in `lib/features/camera/presentation/widgets/camera_preview_widget.dart`:

```dart
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class CameraPreviewWidget extends StatelessWidget {
  final CameraController controller;

  const CameraPreviewWidget({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (!controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.previewSize!.height,
          height: controller.value.previewSize!.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}
```

Note: `previewSize` has width/height swapped because the camera sensor is in landscape orientation but the phone is in portrait. So we swap them in the `SizedBox`.

- [ ] **Step 2: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 3: Commit**

```bash
git add lib/features/camera/presentation/widgets/camera_preview_widget.dart
git commit -m "fix(camera): use FittedBox cover to fix stretched viewfinder"
```

---

### Task 4: Create GalleryThumbnailButton widget

**Files:**
- Create: `lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart`

- [ ] **Step 1: Create the widget**

Create `lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart`:

```dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';

class GalleryThumbnailButton extends StatelessWidget {
  final String? lastPhotoPath;
  final VoidCallback onTap;

  const GalleryThumbnailButton({
    super.key,
    this.lastPhotoPath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.onBackground, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: lastPhotoPath != null
            ? Image.file(
                File(lastPhotoPath!),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.photo_library,
                  color: AppColors.onBackground,
                ),
              )
            : const Icon(
                Icons.photo_library,
                color: AppColors.onBackground,
              ),
      ),
    );
  }
}
```

- [ ] **Step 2: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 3: Commit**

```bash
git add lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart
git commit -m "feat(camera): add GalleryThumbnailButton widget"
```

---

### Task 5: Redesign camera page — new bottom bar with gallery button

**Files:**
- Modify: `lib/features/camera/presentation/pages/camera_page.dart`

- [ ] **Step 1: Rewrite camera page with new bottom bar layout and gallery navigation**

Replace entire file `lib/features/camera/presentation/pages/camera_page.dart`:

```dart
import 'package:camera/camera.dart' hide FlashMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';
import 'package:klik/features/camera/presentation/widgets/camera_preview_widget.dart';
import 'package:klik/features/camera/presentation/widgets/capture_button.dart';
import 'package:klik/features/camera/presentation/widgets/flash_toggle_button.dart';
import 'package:klik/features/camera/presentation/widgets/gallery_thumbnail_button.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/pages/gallery_page.dart';

class CameraPage extends StatefulWidget {
  final CameraBloc cameraBloc;

  const CameraPage({
    super.key,
    required this.cameraBloc,
  });

  @override
  State<CameraPage> createState() => _CameraPageState(
    cameraBloc: cameraBloc,
  );
}

class _CameraPageState extends State<CameraPage> {
  late final CameraBloc _cameraBloc;

  _CameraPageState({
    required CameraBloc cameraBloc,
  }) : _cameraBloc = cameraBloc;

  void _openGallery() {
    final galleryBloc = sl<GalleryBloc>();
    galleryBloc.add(const LoadPhotos());
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: galleryBloc,
          child: GalleryPage(galleryBloc: galleryBloc),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cameraBloc,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: BlocConsumer<CameraBloc, CameraState>(
          listener: (context, state) {
            if (state is CameraCaptureSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Photo captured!'),
                  duration: Duration(seconds: 1),
                ),
              );
            } else if (state is CameraError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is CameraInitializing) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is CameraError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.message,
                      style: Theme.of(context).textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: _openGallery,
                          child: const Text('Go to Gallery'),
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton(
                          onPressed: () {
                            _cameraBloc.add(const InitializeCameraEvent());
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }

            if (state is CameraReady || state is CameraCapturing) {
              final controller = state is CameraReady
                  ? state.controller
                  : (state as CameraCapturing).controller;
              final flashMode = state is CameraReady
                  ? state.flashMode
                  : (state as CameraCapturing).flashMode;
              final isCapturing = state is CameraCapturing;
              final lastPhotoPath = state is CameraReady
                  ? state.lastPhotoPath
                  : null;

              if (controller == null || !controller.value.isInitialized) {
                return const Center(child: CircularProgressIndicator());
              }

              return _buildCameraView(
                context,
                controller,
                flashMode,
                isCapturing,
                lastPhotoPath,
              );
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  Widget _buildCameraView(
    BuildContext context,
    CameraController controller,
    FlashMode flashMode,
    bool isCapturing,
    String? lastPhotoPath,
  ) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(child: CameraPreviewWidget(controller: controller)),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FlashToggleButton(
                  flashMode: flashMode,
                  onTap: isCapturing
                      ? () {}
                      : () => _cameraBloc.add(const ToggleFlashEvent()),
                ),
                CaptureButton(
                  onTap: () => _cameraBloc.add(const CapturePhotoEvent()),
                  isCapturing: isCapturing,
                ),
                GalleryThumbnailButton(
                  lastPhotoPath: lastPhotoPath,
                  onTap: _openGallery,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 3: Commit**

```bash
git add lib/features/camera/presentation/pages/camera_page.dart
git commit -m "feat(camera): redesign bottom bar with flash/shutter/gallery layout"
```

---

### Task 6: Simplify HomePage — remove bottom nav and IndexedStack

**Files:**
- Modify: `lib/features/home/presentation/pages/home_page.dart`

- [ ] **Step 1: Rewrite HomePage as a simple camera host**

Replace entire file `lib/features/home/presentation/pages/home_page.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/pages/camera_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final CameraBloc _cameraBloc;

  @override
  void initState() {
    super.initState();
    _cameraBloc = sl<CameraBloc>();
    _cameraBloc.add(const InitializeCameraEvent());
  }

  @override
  void dispose() {
    _cameraBloc.add(const DisposeCameraEvent());
    _cameraBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cameraBloc,
      child: CameraPage(cameraBloc: _cameraBloc),
    );
  }
}
```

- [ ] **Step 2: Fix GalleryPage — remove duplicate bloc.close() and duplicate LoadPhotos**

In `lib/features/gallery/presentation/pages/gallery_page.dart`:

Remove the `_galleryBloc.add(const LoadPhotos());` from `initState` (line 31) — the caller now dispatches this before pushing the page.

Remove the `_galleryBloc.close();` from `dispose` (line 37) — GalleryBloc is a singleton from DI, the page should not close it.

The resulting initState/dispose:
```dart
  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }
```

- [ ] **Step 3: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 4: Commit**

```bash
git add lib/features/home/presentation/pages/home_page.dart \
  lib/features/gallery/presentation/pages/gallery_page.dart
git commit -m "refactor: remove bottom nav, simplify HomePage to camera-only host"
```

---

### Task 7: Clean up unused code

**Files:**
- Modify: `lib/core/utils/file_utils.dart`
- Remove unused `dart:io` import from camera_local_data_source.dart if no longer needed

- [ ] **Step 1: Remove generatePhotoPath and appDirectory from FileUtils**

Replace `lib/core/utils/file_utils.dart` — remove `generatePhotoPath`, `appDirectory`, and the `AppConstants` import since those were only used for the old capture flow:

```dart
import 'dart:io';

class FileUtils {
  FileUtils._();

  static Future<bool> exists(String path) async {
    final File file = File(path);
    return file.exists();
  }

  static Future<void> delete(String path) async {
    final File file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  static Future<int> getFileSize(String path) async {
    final File file = File(path);
    if (await file.exists()) {
      return file.length();
    }
    return 0;
  }
}
```

- [ ] **Step 2: Remove unused imports from camera_local_data_source.dart**

In `lib/features/camera/data/datasources/camera_local_data_source.dart`, remove (if still present):

```dart
import 'dart:io';
import 'package:klik/core/utils/file_utils.dart';
```

Keep `dart:io` only if it's used elsewhere in the file. Check: the `dispose` method doesn't use it. The `File` class is no longer used after removing the copy/delete logic from `capturePhoto`. So remove `dart:io`.

- [ ] **Step 3: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 4: Commit**

```bash
git add lib/core/utils/file_utils.dart \
  lib/features/camera/data/datasources/camera_local_data_source.dart
git commit -m "refactor: remove unused FileUtils methods and dead imports"
```

---

### Task 8: Verify end-to-end

- [ ] **Step 1: Run full test suite**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 2: Verify no presentation→data layer imports remain**

Run: `grep -r "import.*data/(datasources\|repositories)" lib/features/*/presentation/ --include="*.dart"`
Expected: No matches

- [ ] **Step 3: Commit any fixes if needed**
