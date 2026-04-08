# Camera Fixes + UI Redesign

## Context

User testing revealed 4 issues: stretched viewfinder, photos not saving, unnecessary bottom navigation, and permission denied snackbar on launch. This spec addresses all four.

## 1. Fix photo saving

**Problem:** `capturePhoto()` writes to app-private storage via `FileUtils.generatePhotoPath()` and never registers with MediaStore. Photos are invisible to both the file manager and the gallery.

**Fix:**
- After `takePicture()`, save through `PhotoManager.editor.saveImageWithPath()` to register in the device media store
- Create a `SavePhoto` use case in the gallery domain that wraps `GalleryLocalDataSource.savePhoto()` (which already exists but is unused)
- The `CameraBloc` orchestrates: capture → save → update latest thumbnail
- Remove `FileUtils.generatePhotoPath()` and `FileUtils.appDirectory` (no longer needed)
- Delete the temp file from `takePicture()` after saving through PhotoManager

**Flow:**
```
CapturePhotoEvent
  → CameraCapturing state
  → capturePhoto() use case → gets temp XFile path
  → savePhoto() use case → registers with PhotoManager, returns saved path
  → delete temp file
  → CameraCaptureSuccess(photoPath: savedPath)
  → CameraReady (with updated lastPhotoPath)
```

**Files:**
- `lib/features/gallery/domain/usecases/save_photo.dart` (new)
- `lib/features/camera/presentation/bloc/camera_bloc.dart` (add savePhoto dependency, orchestrate)
- `lib/features/camera/data/datasources/camera_local_data_source.dart` (simplify capturePhoto to return temp path only)
- `lib/core/di/injection_container.dart` (register SavePhoto)
- `lib/core/utils/file_utils.dart` (remove generatePhotoPath and appDirectory)

## 2. Fix stretched viewfinder

**Problem:** `CameraPreviewWidget` uses `AspectRatio` inside an `Expanded` parent, which stretches the preview to fill available space regardless of the camera's native aspect ratio.

**Fix:** Replace `AspectRatio` with `FittedBox(fit: BoxFit.cover)` + `ClipRect` to fill the space while maintaining correct proportions (crop edges rather than stretch).

**Files:**
- `lib/features/camera/presentation/widgets/camera_preview_widget.dart`

## 3. Fix permission denied on launch

**Problem:** `HomePage.initState()` loads gallery photos immediately, triggering `PhotoManager.requestPermissionExtend()` before the user grants permission.

**Fix:** With the new UI (no gallery tab), photos are only loaded when the user opens the gallery page. Camera page only requests camera permission. Gallery page requests photo permission on open.

**Files:**
- `lib/features/home/presentation/pages/home_page.dart` (remove LoadPhotos on init)

## 4. UI Redesign — Single camera page with gallery button

**Remove:** Bottom navigation bar, `IndexedStack`, separate gallery tab.

**Camera page bottom bar layout:** `[Flash Toggle] — [Shutter] — [Gallery Thumbnail]`

- Gallery button shows a circular thumbnail of the last captured photo
- Falls back to `photo_library` icon when no photos exist
- Tapping gallery pushes full-screen `GalleryPage` via `Navigator.push()`
- After capture, thumbnail updates to show newly captured photo
- `GalleryPage` gets AppBar with back button (automatic from Navigator)

**New state field:** `CameraReady` gets an optional `lastPhotoPath` field to drive the gallery thumbnail.

**New widget:** `GalleryThumbnailButton` — displays circular thumbnail or fallback icon, triggers navigation.

**New use case:** `GetLatestPhoto` — returns the most recent photo from the gallery (used after capture to update thumbnail).

**Files:**
- `lib/features/camera/presentation/bloc/camera_state.dart` (add lastPhotoPath to CameraReady)
- `lib/features/camera/presentation/bloc/camera_bloc.dart` (fetch latest photo after capture)
- `lib/features/camera/presentation/bloc/camera_event.dart` (add UpdateLastPhoto event)
- `lib/features/camera/presentation/widgets/gallery_thumbnail_button.dart` (new)
- `lib/features/camera/presentation/pages/camera_page.dart` (new bottom bar layout, gallery nav)
- `lib/features/home/presentation/pages/home_page.dart` (simplify to just camera, no tabs)
- `lib/features/gallery/presentation/pages/gallery_page.dart` (remove duplicate LoadPhotos, remove duplicate bloc.close())
- `lib/features/gallery/domain/usecases/get_latest_photo.dart` (new)
- `lib/features/gallery/data/datasources/gallery_local_data_source.dart` (add getLatestPhoto method)
- `lib/core/di/injection_container.dart` (register new use cases)

## Verification

1. Launch app → camera preview fills screen without stretching, no permission snackbar
2. Take photo → snackbar "Photo captured!", gallery thumbnail updates to show the photo
3. Tap gallery thumbnail → navigates to gallery page showing the captured photo
4. Back button → returns to camera
5. Photo visible in device's photo gallery app (registered in MediaStore)
