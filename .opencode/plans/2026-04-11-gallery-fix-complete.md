# Gallery Display Fix - Implementation Plan

**Goal:** Fix broken photo thumbnails and empty gallery after returning from photo viewer, with proper Flutter version compatibility and state management.

**Decisions Made:**
1. ✅ Upgrade Flutter SDK constraint to ^3.12.0 (fix PopScope compatibility)
2. ✅ Clear selection when closing photo viewer (UX: viewer exit resets selection)
3. ✅ Add mandatory BLoC tests only (UI widget tests deferred)

**Root Causes Addressed:**
- `PhotoGridItem` used `Image.network()` for local files → should use `Image.file()`
- No `ClosePhotoViewer` event to restore state when navigating back
- Flutter version mismatch: `PopScope` requires 3.12+, SDK constraint was 3.11

---

## Phase 1: Analysis & Preparation

**Status:** Already completed via code review
- Identified 4 tasks from original plan, all implemented
- Found 3 critical issues: SDK incompatibility, selection state bug, missing tests
- Decisions taken on resolution approach

---

## Phase 2: Design

### 2.1 Flutter Version Fix
**Approach:** Upgrade SDK constraint in `pubspec.yaml` from `^3.11.4` to `^3.12.0`.

**Trade-offs:**
- ✅ Enables use of modern APIs (`PopScope`, `onPopInvokedWithResult`)
- ✅ No deprecated code
- ⚠️ Requires team Flutter 3.12+ installed
- ⚠️ May affect other dependencies (but none in this project use deprecated 3.11-only APIs)

**Decision:** Upgrade is safe and recommended.

### 2.2 State Management: Clear Selection on Viewer Close
**Approach:** When `ClosePhotoViewer` is dispatched, emit `GalleryLoaded` with **empty selection** (`selectedPhotoIds: {}, isSelecting: false`).

**Rationale:**
- Standard gallery UX varies: some preserve, some clear
- User decision: **clear selection** on viewer close
- Simpler state transition: no need to modify `PhotoViewing` state
- Matches typical "drill-down resets selection" pattern

**State Transition:**
```
GalleryLoaded(photos, selectedPhotoIds: {A, B}, isSelecting: true)
    → ViewPhoto (index 0)
    → PhotoViewing(photos, currentIndex: 0)
    → ClosePhotoViewer
    → GalleryLoaded(photos, selectedPhotoIds: {}, isSelecting: false) ✅
```

**Implementation:** Modify `_onClosePhotoViewer` to explicitly clear selection:
```dart
void _onClosePhotoViewer(ClosePhotoViewer event, Emitter<GalleryState> emit) {
  final currentState = state;
  if (currentState is! PhotoViewing) return;

  emit(GalleryLoaded(
    photos: currentState.photos,
    selectedPhotoIds: const {},
    isSelecting: false,
  ));
}
```

### 2.3 Test Coverage
**Scope:** BLoC tests only (UI widget tests deferred per user decision).

**Required Test Cases:**
1. `ClosePhotoViewer` emits `GalleryLoaded` with cleared selection from `PhotoViewing`
2. `ClosePhotoViewer` does nothing if state is not `PhotoViewing`
3. (Implicit) Existing tests must still pass

**Test Strategy:**
- Use `bloc_test` package with `blocTest` helper
- Seed state with `GalleryLoaded` (with selection), add `ViewPhoto` to reach `PhotoViewing`, then add `ClosePhotoViewer`
- Verify final state is `GalleryLoaded` with empty selection

---

## Phase 3: Implementation Steps

### Task 1: Upgrade Flutter SDK Constraint
**Files to modify:**
- `pubspec.yaml` (line 22)

**Steps:**
1. Change `sdk: ^3.11.4` → `sdk: ^3.12.0`
2. Run `flutter pub get` to update lockfile
3. Verify no other dependency constraints conflict

**Commit:** `chore(gallery): upgrade Flutter SDK to ^3.12.0 for PopScope support`

---

### Task 2: Fix ClosePhotoViewer Handler to Clear Selection
**Files to modify:**
- `lib/features/gallery/presentation/bloc/gallery_bloc.dart` (lines 162-167)

**Changes:**
```dart
// Before:
void _onClosePhotoViewer(ClosePhotoViewer event, Emitter<GalleryState> emit) {
  final currentState = state;
  if (currentState is! PhotoViewing) return;
  emit(GalleryLoaded(photos: currentState.photos));
}

// After:
void _onClosePhotoViewer(ClosePhotoViewer event, Emitter<GalleryState> emit) {
  final currentState = state;
  if (currentState is! PhotoViewing) return;
  emit(GalleryLoaded(
    photos: currentState.photos,
    selectedPhotoIds: const {},
    isSelecting: false,
  ));
}
```

**Commit:** `fix(gallery): clear selection when closing photo viewer`

---

### Task 3: Add BLoC Tests for ClosePhotoViewer
**Files to modify:**
- `test/features/gallery/presentation/bloc/gallery_bloc_test.dart` (add new test cases at end)

**Test Cases to Add:**

**Test 1:** ClosePhotoViewer clears selection
```dart
blocTest<GalleryBloc, GalleryState>(
  'should emit GalleryLoaded with cleared selection when ClosePhotoViewer from PhotoViewing',
  build: () => bloc,
  seed: () => GalleryLoaded(
    photos: testPhotos,
    selectedPhotoIds: {testPhotos.first.id, testPhotos.last.id},
    isSelecting: true,
  ),
  act: (bloc) => bloc
    ..add(ViewPhoto(photo: testPhotos.first, index: 0))
    ..add(const ClosePhotoViewer()),
  expect: () => [
    PhotoViewing(photos: testPhotos, currentIndex: 0),
    GalleryLoaded(
      photos: testPhotos,
      selectedPhotoIds: const {},
      isSelecting: false,
    ),
  ],
);
```

**Test 2:** ClosePhotoViewer does nothing if state is not PhotoViewing
```dart
blocTest<GalleryBloc, GalleryState>(
  'should not emit when ClosePhotoViewer added in non-PhotoViewing state',
  build: () => bloc,
  seed: () => GalleryLoaded(photos: testPhotos),
  act: (bloc) => bloc.add(const ClosePhotoViewer()),
  expect: () => [],
);
```

**Commit:** `test(gallery): add ClosePhotoViewer BLoC tests`

---

### Task 4: Run Test Suite
**Command:**
```bash
flutter test
```

**Expected:** All tests pass, including new tests.

**If failures:** Debug and fix before proceeding.

**Commit:** (no commit - test run is verification)

---

### Task 5: Run Static Analysis
**Command:**
```bash
flutter analyze
```

**Expected:** No errors, no warnings.

**Commit:** (no commit - analysis is verification)

---

### Task 6: Build Debug APK
**Command:**
```bash
flutter build apk --debug
```

**Expected:** Build succeeds without errors.

**Manual Verification:**
1. Install APK on device/emulator
2. Take a photo (or ensure gallery has photos)
3. Open gallery → verify thumbnails display correctly (not broken icons)
4. Long-press a photo to enter selection mode → select multiple photos
5. Tap a selected photo to open photo viewer
6. Press back button (system or app bar)
7. **Verify:** All photos are now unselected (selection cleared)
8. Repeat open/close viewer multiple times to confirm stability
9. Test with large gallery (20+ photos) for performance

**Commit:** (no commit - manual verification)

---

## Phase 4: Final Commit & Cleanup

**Final commit** (if all above commits not already made separately):
```bash
git add .
git commit -m "feat(gallery): fix thumbnail display and viewer state restoration

- Upgrade Flutter SDK to ^3.12.0 for PopScope compatibility
- Fix PhotoGridItem to use Image.file for local photo paths
- Add ClosePhotoViewer event to restore GalleryLoaded state
- Clear photo selection when closing photo viewer
- Add comprehensive BLoC tests for ClosePhotoViewer"
```

---

## Dependencies & Order

**Strict order (TDD principle):**
1. Task 1 (SDK upgrade) → must be first, PopScope already in code
2. Task 3 (write tests) → write failing tests first
3. Task 2 (fix handler) → make tests pass
4. Task 4 (run tests) → verify all pass
5. Task 5 (analyze) → code quality check
6. Task 6 (build APK) → final integration verification

**Dependencies:**
- Task 2 depends on Task 1 (PopScope requires Flutter 3.12)
- Task 3 depends on Task 2 (tests target the handler logic)
- Task 4 depends on Tasks 2 & 3 (tests must exist and pass)
- Task 6 depends on all previous (build requires compiling code)

---

## Files Modified Summary

| File | Changes |
|------|---------|
| `pubspec.yaml` | SDK constraint: ^3.11.4 → ^3.12.0 |
| `lib/features/gallery/presentation/bloc/gallery_bloc.dart` | `_onClosePhotoViewer` emits cleared selection |
| `test/features/gallery/presentation/bloc/gallery_bloc_test.dart` | Add 2 new blocTest cases |

**Already implemented (from original plan, no changes needed):**
- `lib/features/gallery/presentation/widgets/photo_grid_item.dart` → uses `Image.file`
- `lib/features/gallery/presentation/bloc/gallery_event.dart` → has `ClosePhotoViewer`
- `lib/features/gallery/presentation/pages/photo_viewer_page.dart` → uses `PopScope`

---

## Risk Mitigation

| Risk | Impact | Mitigation |
|------|--------|------------|
| Flutter 3.12 not installed | Build failure | Check `flutter --version` before starting; team must upgrade |
| Other dependencies require older SDK | Pub get failure | Review `pubspec.yaml` dependencies; all are compatible with 3.12+ |
| Tests fail due to state changes | Broken build | Ensure test expectations match new behavior (cleared selection) |
| Manual verification fails | UX bug | Test thoroughly on device; check selection clearing behavior |

---

## Success Criteria

✅ All tests pass (`flutter test`)
✅ No analysis errors (`flutter analyze`)
✅ APK builds successfully (`flutter build apk --debug`)
✅ Manual test: selection clears when returning from photo viewer
✅ Manual test: thumbnails display correctly (no broken images)
✅ No regressions in existing gallery functionality

---

**Plan Location:** `.opencode/plans/2026-04-11-gallery-fix-complete.md`

**Estimated Effort:** 15-20 minutes (SDK upgrade + 1 line code change + 2 tests + verification)
