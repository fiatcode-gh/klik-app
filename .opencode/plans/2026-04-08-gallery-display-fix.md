# Gallery Display Fix Plan

**Goal:** Fix broken photo thumbnails in gallery grid and empty gallery after returning from photo viewer.

**Root Causes:**
1. `PhotoGridItem` uses `Image.network()` for local file paths - should use `Image.file()`
2. No `ClosePhotoViewer` event to restore `GalleryLoaded` state when navigating back from photo viewer

**Tech Stack:** Flutter, BLoC, photo_manager

---

## Task 1: Fix PhotoGridItem to use Image.file

**File:** `lib/features/gallery/presentation/widgets/photo_grid_item.dart`

Change `Image.network` to `Image.file`:

```dart
// Before (line 31):
Image.network(
  photo.path,
  ...
)

// After:
Image.file(
  File(photo.path),
  ...
)
```

Add import at top:
```dart
import 'dart:io';
```

- [ ] **Step 1: Add dart:io import and change Image.network to Image.file**

- [ ] **Step 2: Run tests**

```bash
flutter test
```

- [ ] **Step 3: Commit**

```bash
git add lib/features/gallery/presentation/widgets/photo_grid_item.dart
git commit -m "fix(gallery): use Image.file for local photo paths in grid"
```

---

## Task 2: Add ClosePhotoViewer event

**File:** `lib/features/gallery/presentation/bloc/gallery_event.dart`

Add new event after `ViewPhoto`:

```dart
class ClosePhotoViewer extends GalleryEvent {
  const ClosePhotoViewer();
}
```

- [ ] **Step 1: Add ClosePhotoViewer event class**

- [ ] **Step 2: Commit**

```bash
git add lib/features/gallery/presentation/bloc/gallery_event.dart
git commit -m "feat(gallery): add ClosePhotoViewer event"
```

---

## Task 3: Handle ClosePhotoViewer in GalleryBloc

**File:** `lib/features/gallery/presentation/bloc/gallery_bloc.dart`

Register handler in constructor:

```dart
on<ClosePhotoViewer>(_onClosePhotoViewer);
```

Add handler method:

```dart
void _onClosePhotoViewer(ClosePhotoViewer event, Emitter<GalleryState> emit) {
  final currentState = state;
  if (currentState is! PhotoViewing) return;

  emit(GalleryLoaded(photos: currentState.photos));
}
```

- [ ] **Step 1: Register ClosePhotoViewer handler and implement method**

- [ ] **Step 2: Run tests**

```bash
flutter test
```

- [ ] **Step 3: Commit**

```bash
git add lib/features/gallery/presentation/bloc/gallery_bloc.dart
git commit -m "fix(gallery): handle ClosePhotoViewer to restore GalleryLoaded state"
```

---

## Task 4: Dispatch ClosePhotoViewer on pop from PhotoViewerPage

**File:** `lib/features/gallery/presentation/pages/photo_viewer_page.dart`

Wrap `Scaffold` with `PopScope` to dispatch event when navigating back:

```dart
// In build method, wrap Scaffold:
return BlocProvider.value(
  value: widget.galleryBloc,
  child: PopScope(
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) {
        widget.galleryBloc.add(const ClosePhotoViewer());
      }
    },
    child: Scaffold(
      ...
    ),
  ),
);
```

- [ ] **Step 1: Wrap Scaffold with PopScope and dispatch ClosePhotoViewer**

- [ ] **Step 2: Run tests**

```bash
flutter test
```

- [ ] **Step 3: Commit**

```bash
git add lib/features/gallery/presentation/pages/photo_viewer_page.dart
git commit -m "fix(gallery): dispatch ClosePhotoViewer when leaving photo viewer"
```

---

## Task 5: Build and verify

- [ ] **Step 1: Build debug APK**

```bash
flutter build apk --debug
```

- [ ] **Step 2: Test on device:**
  - Take a photo
  - Open gallery - verify thumbnails display correctly (not broken icons)
  - Tap a photo to open viewer
  - Press back - verify gallery still shows all photos
  - Repeat open/close viewer multiple times to confirm stability
