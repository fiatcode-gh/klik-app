# Implementation Plan: Critical & High-Priority Fixes

**Project:** Klik App  
**Stack:** Flutter · BLoC · Clean Architecture · DDD · GetIt  
**Date:** 2026-04-12  
**Phase:** Pre-feature Stabilization  

---

## 📋 Executive Summary

This plan addresses **4 critical bugs** and **4 high-priority issues** identified in the code review. The goal is to stabilize the codebase before adding new features. All changes respect the project's Clean Architecture, BLoC pattern, and "no code generation" policy.

**Estimated Scope:** 8-12 hours of focused work  
**Risk Level:** Low (isolated changes, well-tested patterns)  
**Breaking Changes:** None (all fixes are backward-compatible)

---

## 🎯 Priority Matrix

| Priority | Issue | Impact | Effort |
|----------|-------|--------|--------|
| 🔴 Critical | GalleryPage navigation bug (duplicate pages) | App crash / UX break | 30 min |
| 🔴 Critical | Repository tests mock implementations (0 coverage) | Quality gate broken | 2 hours |
| 🔴 Critical | PhotoViewerPage controller conditional init | Crash on state change | 30 min |
| 🔴 Critical | Deprecated WillPopScope API | Future compatibility | 15 min |
| 🟠 High | PermissionService not in GetIt | DI violation | 15 min |
| 🟠 High | Flash support status not propagated | UX bug on devices without flash | 45 min |
| 🟠 High | Dead code: FileUtils unused | Code bloat | 5 min |
| 🟠 High | Pointless domain repository tests | False confidence | 30 min |

**Total Estimated Time:** ~5 hours (with testing)

---

## 📊 Architecture Impact

### Layers Affected
- **Presentation:** GalleryPage, PhotoViewerPage, CameraBloc (flash support)
- **Data:** CameraLocalDataSource (PermissionService injection)
- **Core:** DI container (PermissionService registration)
- **Tests:** Repository implementation tests, domain repository tests

### Dependencies Between Fixes
```
PermissionService fix → CameraLocalDataSource (no dependency)
Flash support fix → CameraLocalDataSource → CameraBloc → CameraPage UI
Gallery navigation fix → GalleryPage (standalone)
Controller fix → PhotoViewerPage (standalone)
Repository tests → Require understanding of data source mocks
Domain tests removal → After repository tests fixed
Dead code removal → Standalone
```

**Recommended Order:**
1. DI fix (PermissionService) – clears the way for other changes
2. Flash support propagation – touches multiple layers
3. Gallery navigation bug – high impact, quick win
4. PhotoViewerPage fixes – quick wins
5. Repository test rewrites – largest effort, independent
6. Cleanup (dead code, domain tests) – final sweep

---

## 📋 Detailed Task Breakdown

---

### Phase 1: Dependency Injection Fixes

#### Task 1.1: Register PermissionService in GetIt
**File:** `lib/core/di/injection_container.dart`  
**Layer:** Core/DI  
**Estimated Time:** 15 min

**Problem:** `CameraLocalDataSource` directly instantiates `PermissionService` instead of injecting via GetIt, violating the "all dependencies registered" convention.

**Current Code:**
```dart
// injection_container.dart (line 30-32)
sl.registerLazySingleton<CameraLocalDataSource>(
  () => CameraLocalDataSource(),
);
```

```dart
// camera_local_data_source.dart (line 14-15)
CameraLocalDataSource({PermissionService? permissionService})
  : _permissionService = permissionService ?? PermissionService();
```

**Solution:**
1. Add registration for `PermissionService` in `initDependencies()`:
   ```dart
   sl.registerLazySingleton<PermissionService>(
     () => PermissionService(),
   );
   ```
2. Update `CameraLocalDataSource` constructor to require `PermissionService` (no optional parameter):
   ```dart
   CameraLocalDataSource({required PermissionService permissionService})
     : _permissionService = permissionService;
   ```
3. Update GetIt registration to inject it:
   ```dart
   sl.registerLazySingleton<CameraLocalDataSource>(
     () => CameraLocalDataSource(permissionService: sl<PermissionService>()),
   );
   ```

**Test Impact:** None (no tests for DI directly)

**Validation:**
- Run `flutter analyze` – no errors
- Run `flutter test` – all tests pass (mocks may need adjustment)

---

### Phase 2: Flash Support Propagation

#### Task 2.1: Compute and expose flash support in CameraLocalDataSource
**File:** `lib/features/camera/data/datasources/camera_local_data_source.dart`  
**Layer:** Data  
**Estimated Time:** 15 min

**Problem:** `_isFlashSupported` is computed in `_checkFlashSupport()` during `initialize()`, but never returned to the BLoC or UI. The `CameraReady` state includes `isFlashSupported` field but it's always `true` (default).

**Current Code:**
```dart
// camera_bloc.dart line 52-57
result.fold(
  (failure) => emit(CameraError(...)),
  (_) => emit(
    CameraReady(
      flashMode: FlashMode.off,
      controller: controllerProvider.controller,
      // isFlashSupported missing here!
    ),
  ),
);
```

**Solution:**
1. In `CameraBloc._onInitializeCamera`, after successful initialization, call `isFlashSupported()` from the repository:
   ```dart
   final flashSupportedResult = await repository.isFlashSupported();
   final isFlashSupported = flashSupportedResult.getOrElse(() => false);
   emit(CameraReady(
     flashMode: FlashMode.off,
     controller: controllerProvider.controller,
     isFlashSupported: isFlashSupported,
   ));
   ```
   *Note: Need to inject `CameraRepository` into `CameraBloc` (already injected as part of use cases; can call `setFlashMode` use case's repository or add a direct reference).*

2. **Better approach:** Add `isFlashSupported` field to `CameraReady` state and populate it from the data source.

**Implementation Options:**
- **Option A:** Inject `CameraRepository` directly into `CameraBloc` (cleanest)
- **Option B:** Use existing `SetFlashMode` use case's repository via a getter (hacky)
- **Option C:** Store flash support in `CameraControllerProvider` and read from there

**Recommended:** Option A – Add `CameraRepository` as a field in `CameraBloc` and register it in `injection_container.dart`.

**Changes Required:**
1. `CameraBloc` constructor: add `final CameraRepository cameraRepository;`
2. `injection_container.dart`: pass `sl<CameraRepository>()` to `CameraBloc`
3. `_onInitializeCamera`: call `cameraRepository.isFlashSupported()` and include result in `CameraReady`

**Test Impact:** Update `camera_bloc_test.dart` to verify `isFlashSupported` is set correctly in state.

---

#### Task 2.2: Update CameraPage UI to respect flash support
**File:** `lib/features/camera/presentation/pages/camera_page.dart` (or relevant widget)  
**Layer:** Presentation  
**Estimated Time:** 20 min

**Problem:** Flash toggle button is always visible/active even when flash is unsupported.

**Solution:**
1. In the widget that renders the flash toggle (likely `camera_page.dart` or a camera control widget), conditionally show/hide or enable/disable based on `state.isFlashSupported`.
2. Example pattern:
   ```dart
   if (state is CameraReady) {
     IconButton(
       icon: Icon(Icons.flash_on),
       onPressed: state.isFlashSupported
           ? () => _toggleFlash(context)
           : null, // disabled if unsupported
     );
   }
   ```

**Files to Check:**
- `lib/features/camera/presentation/pages/camera_page.dart`
- `lib/features/camera/presentation/widgets/camera_controls.dart` (if exists)

**Validation:** Manual test on device without flash (or mock the check to return false).

---

### Phase 3: Gallery Navigation Bug Fix

#### Task 3.1: Add listenWhen to BlocListener in GalleryPage
**File:** `lib/features/gallery/presentation/pages/gallery_page.dart`  
**Layer:** Presentation  
**Estimated Time:** 10 min

**Problem:** `BlocListener` pushes a new `PhotoViewerPage` on every `PhotoViewing` state emission, causing infinite stack when swiping.

**Current Code (lines 45-61):**
```dart
BlocConsumer<GalleryBloc, GalleryState>(
  listener: (context, state) {
    if (state is PhotoViewing) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PhotoViewerPage(galleryBloc: _galleryBloc),
        ),
      );
    }
  },
  ...
)
```

**Solution:** Add `listenWhen` to only react when transitioning *into* `PhotoViewing`:
```dart
BlocConsumer<GalleryBloc, GalleryState>(
  listenWhen: (previous, current) =>
      current is PhotoViewing && previous is! PhotoViewing,
  listener: (context, state) {
    if (state is PhotoViewing) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PhotoViewerPage(galleryBloc: _galleryBloc),
        ),
      );
    }
  },
  ...
)
```

**Test Impact:** Must add widget test to verify navigation occurs only once.

---

### Phase 4: PhotoViewerPage Stability Fixes

#### Task 4.1: Fix PageController initialization
**File:** `lib/features/gallery/presentation/pages/photo_viewer_page.dart`  
**Layer:** Presentation  
**Estimated Time:** 15 min

**Problem:** `_pageController` is `late` and only initialized in `initState` if state is `PhotoViewing`. If state changes to non-`PhotoViewing` and back, or if built with different state, accessing `_pageController` crashes.

**Current Code (lines 24, 30-38):**
```dart
late PageController _pageController;

@override
void initState() {
  super.initState();
  final state = widget.galleryBloc.state;
  if (state is PhotoViewing) {
    _pageController = PageController(initialPage: state.currentIndex);
  }
  // ... other init
}
```

**Solution:** Always initialize `_pageController` with a safe default:
```dart
late PageController _pageController;

@override
void initState() {
  super.initState();
  final state = widget.galleryBloc.state;
  if (state is PhotoViewing) {
    _pageController = PageController(initialPage: state.currentIndex);
  } else {
    _pageController = PageController(initialPage: 0);
  }
}
```

**Better Solution:** Listen to state changes via `BlocListener` and update controller when entering `PhotoViewing`:
```dart
@override
void initState() {
  super.initState();
  _pageController = PageController(initialPage: 0);
  // Update in listener when state becomes PhotoViewing
}
```

**Validation:** Widget test that rebuilds with different states.

---

#### Task 4.2: Replace deprecated WillPopScope with PopScope
**File:** `lib/features/gallery/presentation/pages/photo_viewer_page.dart`  
**Layer:** Presentation  
**Estimated Time:** 10 min

**Problem:** `WillPopScope` is deprecated in favor of `PopScope` (Android predictive back).

**Current Code (line 51):**
```dart
WillPopScope(
  onWillPop: () async {
    widget.galleryBloc.add(const ClosePhotoViewer());
    return true;
  },
  child: ...
)
```

**Solution:** Replace with `PopScope`:
```dart
PopScope(
  onPopInvoked: (didPop) {
    if (!didPop) {
      widget.galleryBloc.add(const ClosePhotoViewer());
    }
  },
  child: ...
)
```

**Note:** `PopScope` has different semantics – `onPopInvoked` is called after the pop is confirmed. The old `onWillPop` returned a future bool to control whether pop happens. With `PopScope`, you typically don't need to return anything; just handle cleanup.

**Simpler approach if logic is simple:**
```dart
PopScope(
  onPopInvokedWithResult: (didPop, result) {
    widget.galleryBloc.add(const ClosePhotoViewer());
  },
  child: ...
)
```

**Validation:** Test back button behavior on Android.

---

### Phase 5: Repository Test Rewrites

#### Task 5.1: Understand existing repository implementations
**Files:** 
- `lib/features/camera/data/repositories/camera_repository_impl.dart`
- `lib/features/gallery/data/repositories/gallery_repository_impl.dart`
- `lib/features/gallery/data/repositories/photo_repository_impl.dart`

**Layer:** Data  
**Estimated Time:** 30 min (analysis)

**Goal:** Verify what these repositories actually do (they're thin pass-throughs) and design tests that verify:
- Correct delegation to data sources
- Error mapping (if any – they don't add logic, but tests should verify that errors from data sources propagate correctly)

**Key Insight:** These repositories have no logic – they simply call the data source. Tests should:
1. Mock the data source (not the repository)
2. Instantiate the real repository implementation
3. Verify that repository methods call the correct data source methods
4. Verify that `Either` results are passed through unchanged

---

#### Task 5.2: Rewrite CameraRepositoryImpl tests
**File:** `test/features/camera/data/repositories/camera_repository_impl_test.dart`  
**Layer:** Test/Data  
**Estimated Time:** 45 min

**Current Problem:** Test mocks `CameraRepository` interface and verifies the mock. This tests nothing.

**Solution Structure:**
```dart
// Mock the data source, not the repository
class MockCameraLocalDataSource extends Mock implements CameraLocalDataSource {}

void main() {
  late MockCameraLocalDataSource mockDataSource;
  late CameraRepositoryImpl repository;

  setUp(() {
    mockDataSource = MockCameraLocalDataSource();
    repository = CameraRepositoryImpl(localDataSource: mockDataSource);
  });

  group('CameraRepositoryImpl', () {
    test('initialize should delegate to data source', () async {
      when(() => mockDataSource.initialize())
          .thenAnswer((_) async => Either.right(null));

      final result = await repository.initialize();

      expect(result, Either.right(null));
      verify(() => mockDataSource.initialize()).called(1);
    });

    test('initialize should propagate failure from data source', () async {
      when(() => mockDataSource.initialize())
          .thenAnswer((_) async => Either.left(CameraFailure(message: 'Error')));

      final result = await repository.initialize();

      expect(result, Either.left(CameraFailure(message: 'Error')));
    });

    // Repeat for: dispose, setFlashMode, getFlashMode, capturePhoto, isFlashSupported
  });
}
```

**Tests to Write:**
- `initialize` – success & failure
- `dispose` – success & failure
- `setFlashMode` – success & failure
- `getFlashMode` – returns mode & failure
- `capturePhoto` – returns path & failure
- `isFlashSupported` – returns bool & failure

**Total:** ~8-10 tests

---

#### Task 5.3: Rewrite GalleryRepositoryImpl tests
**File:** `test/features/gallery/data/repositories/gallery_repository_impl_test.dart`  
**Layer:** Test/Data  
**Estimated Time:** 45 min

**Same pattern:** Mock `GalleryLocalDataSource`, test `GalleryRepositoryImpl`.

**Tests to Write:**
- `getPhotos` – returns list, propagates failure
- `deletePhotos` – success, propagates failure
- `getPhotoById` – returns photo, propagates failure
- `refreshPhotos` – success, propagates failure
- `savePhoto` – returns path, propagates failure

**Total:** ~8 tests (2 per method)

---

#### Task 5.4: Rewrite PhotoRepositoryImpl tests
**File:** `test/features/gallery/data/repositories/photo_repository_impl_test.dart`  
**Layer:** Test/Data  
**Estimated Time:** 45 min

**Special considerations:** `PhotoRepositoryImpl.sharePhoto` and `copyToClipboard` have try-catch logic that wraps errors in `StorageFailure`. Tests should verify:
- Successful share/copy returns `Right(null)`
- File not found returns `Left(StorageFailure)`
- Platform exceptions are caught and wrapped
- Generic exceptions are caught and wrapped

**Mock:** `GalleryLocalDataSource` for `getMetadata`; for share/copy, we test the actual logic with real `File` checks (use `fake_async` or temp files if needed, but simpler: mock `File` existence checks via `dart:io` test utilities or just test the logic flow).

**Simpler approach:** Since `PhotoRepositoryImpl` uses `dart:io` directly, we can mock `File` using `mocktail` with `when(() => File(any()).exists())...` but `File` is a constructor – tricky. Better to use a **fake filesystem** like `fake_async` or just test the happy path with real temp files, or skip testing `dart:io` details and focus on error handling.

**Recommended:** Use `mocktail` to mock `File` via `registerFallbackValue` and `when(() => File(any()).exists())` – but `File` is a class, not easily mockable. Alternative: **wrap `File` in an abstraction** (FileSystem) – but that's refactoring beyond the fix.

**Pragmatic approach:** 
- For `getMetadata`: mock `localDataSource.getMetadata()` (it's a pass-through)
- For `sharePhoto` and `copyToClipboard`: test only the success path with a dummy path (the actual sharing/copying is platform code we trust). For failure paths, we can't easily simulate `File` errors without refactoring. **Mark these as integration tests or skip detailed error tests.**

**Given time constraints:** Write minimal tests that verify delegation for `getMetadata`, and for `sharePhoto`/`copyToClipboard`, just test that they return success when no exception occurs (or skip error tests with a `// TODO` comment).

**Better:** Refactor `PhotoRepositoryImpl` to inject a `FileSystem` abstraction – but that's out of scope for this fix. We'll test what we can.

**Suggested tests:**
```dart
test('getMetadata should delegate to data source', () async {
  when(() => mockDataSource.getMetadata('/path'))
      .thenAnswer((_) async => Either.right(testMetadata));
  final result = await repository.getMetadata('/path');
  expect(result, Either.right(testMetadata));
});

test('sharePhoto should return success when file exists', () async {
  // We'll let the real File check happen; use a dummy path that doesn't exist?
  // Actually it will fail. We need to mock the file existence.
  // Given complexity, we might skip this test or use a temp file.
  // For now, we can test that it calls SharePlus correctly?
  // No, we're not mocking SharePlus either.
  // This reveals that PhotoRepositoryImpl is hard to unit test without refactoring.
});
```

**Decision:** Since `PhotoRepositoryImpl` has minimal logic and is mostly platform API calls, we can:
- Keep the existing test (which mocks the repository itself) as an **integration test marker** and rename file to `photo_repository_impl_integration_test.dart`
- Or, remove the test entirely and rely on widget/integration tests

**Better:** Write **unit tests for the error handling logic only** by extracting the file existence check into a separate method that can be mocked. But that's refactoring.

**Compromise:** 
1. Delete `photo_repository_impl_test.dart` (it's useless as-is)
2. Create a minimal test that only tests `getMetadata` delegation (which is pass-through)
3. For `sharePhoto` and `copyToClipboard`, we'll rely on integration tests or manual testing since they're thin wrappers around platform channels.

**Given the review said "tests are broken" and "must be rewritten", we should at least write proper delegation tests for the methods that call the data source. For the ones that don't (share/copy), we can either skip or write simple tests that verify the Either contract.**

Let's check: `PhotoRepositoryImpl` methods:
- `getMetadata` → calls `localDataSource.getMetadata` → testable
- `sharePhoto` → does NOT call data source; uses `File` and `SharePlus` → hard to unit test
- `copyToClipboard` → uses `File` and `Clipboard` → hard to unit test

So only `getMetadata` is a pure delegation. The other two are use case implementations that deserve tests but require either refactoring (inject FileSystem, SharePlus) or integration testing.

**Proposal:** 
- Write a proper test for `getMetadata` delegation
- For `sharePhoto` and `copyToClipboard`, either:
  - a) Skip unit tests and rely on widget/integration tests (acceptable for thin platform wrappers)
  - b) Refactor to make them testable (out of scope for "critical fixes")

I'll go with option (a): remove the broken test file and create a minimal test covering only `getMetadata`. Mark share/copy as needing integration tests.

**Final Decision:** Delete the existing test. Create new test with:
- `getMetadata delegates to data source`
- `getMetadata propagates failure`
- (skip share/copy unit tests – they're integration candidates)

---

#### Task 5.5: Remove domain repository interface tests
**Files:**
- `test/features/camera/domain/repositories/camera_repository_test.dart`
- `test/features/gallery/domain/repositories/gallery_repository_test.dart`
- `test/features/gallery/domain/repositories/photo_repository_test.dart`

**Layer:** Test/Domain  
**Estimated Time:** 15 min

**Problem:** These tests mock the abstract repository interface and verify that the mock works. They test nothing.

**Solution:** Delete these files.

**Rationale:** Abstract interfaces don't need unit tests; their contract is defined by the code that uses them. Testing a mock is pointless.

---

### Phase 6: Cleanup

#### Task 6.1: Remove dead FileUtils code
**File:** `lib/core/utils/file_utils.dart`  
**Layer:** Core  
**Estimated Time:** 5 min

**Problem:** `FileUtils` class is defined but never imported anywhere.

**Solution:** Delete the file.

**Check:** Run `grep -r "FileUtils" lib/` to confirm no references.

---

### Phase 7: Testing & Validation

#### Task 7.1: Write widget test for GalleryPage navigation
**File:** `test/features/gallery/presentation/pages/gallery_page_test.dart` (new or existing)  
**Layer:** Test/Presentation  
**Estimated Time:** 45 min

**Test:** Verify that when state transitions from `GalleryLoaded` to `PhotoViewing`, exactly one `PhotoViewerPage` is pushed. Also verify that subsequent `PhotoViewing` emissions (e.g., from swiping) do NOT push another page.

**Approach:**
```dart
blocTest(
  'should push PhotoViewerPage only when transitioning into PhotoViewing',
  build: () {
    final bloc = GalleryBloc(...);
    // Provide mock dependencies
    return bloc;
  },
  act: (bloc) {
    bloc.add(LoadPhotos());
    // After load, emit PhotoViewing
    bloc.add(ViewPhoto(photo: photo, index: 0));
    // Emit another ViewPhoto (simulating swipe)
    bloc.add(ViewPhoto(photo: photo2, index: 1));
  },
  expect: () => [
    // Loaded state
    isA<GalleryLoaded>(),
    // PhotoViewing state (first time) – should trigger navigation
    isA<PhotoViewing>(),
    // PhotoViewing again – should NOT trigger navigation (listener filtered)
    isA<PhotoViewing>(),
  ],
  verify: (bloc) {
    // Verify Navigator.push called exactly once
    // Use a mock Navigator or pumpWidget with a Navigator observer
  },
);
```

**Implementation:** Use `blocTest` with a `NavigatorObserver` mock to count pushes.

---

#### Task 7.2: Write widget test for PhotoViewerPage controller
**File:** `test/features/gallery/presentation/pages/photo_viewer_page_test.dart`  
**Layer:** Test/Presentation  
**Estimated Time:** 30 min

**Test:** Verify `PageController` is initialized correctly when state is `PhotoViewing` and that it doesn't crash if state changes.

---

#### Task 7.3: Update CameraBloc tests for flash support
**File:** `test/features/camera/presentation/bloc/camera_bloc_test.dart`  
**Layer:** Test/Presentation  
**Estimated Time:** 20 min

**Test:** Verify that `CameraReady` state includes correct `isFlashSupported` value based on repository result.

---

#### Task 7.4: Run full test suite and analyze
**Command:** `flutter test`  
**Layer:** All  
**Estimated Time:** 10 min

Ensure all tests pass. Fix any regressions.

---

## 📁 Files to Modify (Summary)

### New Files
- None (all fixes are modifications/deletions)

### Modified Files
1. `lib/core/di/injection_container.dart` – Register PermissionService, inject into CameraLocalDataSource, inject CameraRepository into CameraBloc
2. `lib/features/camera/data/datasources/camera_local_data_source.dart` – Make constructor require PermissionService
3. `lib/features/camera/presentation/bloc/camera_bloc.dart` – Add CameraRepository field, initialize flash support in state
4. `lib/features/camera/presentation/pages/camera_page.dart` – Hide/disable flash toggle when unsupported
5. `lib/features/gallery/presentation/pages/gallery_page.dart` – Add `listenWhen` to BlocConsumer
6. `lib/features/gallery/presentation/pages/photo_viewer_page.dart` – Fix PageController init, replace WillPopScope
7. `test/features/camera/data/repositories/camera_repository_impl_test.dart` – Complete rewrite
8. `test/features/gallery/data/repositories/gallery_repository_impl_test.dart` – Complete rewrite
9. `test/features/gallery/data/repositories/photo_repository_impl_test.dart` – Replace with minimal delegation test
10. `test/features/camera/presentation/bloc/camera_bloc_test.dart` – Add flash support test
11. `test/features/gallery/presentation/pages/gallery_page_test.dart` – Add navigation test (or create if missing)
12. `test/features/gallery/presentation/pages/photo_viewer_page_test.dart` – Add controller test (or create if missing)

### Deleted Files
1. `lib/core/utils/file_utils.dart` – Dead code
2. `test/features/camera/domain/repositories/camera_repository_test.dart` – Pointless test
3. `test/features/gallery/domain/repositories/gallery_repository_test.dart` – Pointless test
4. `test/features/gallery/domain/repositories/photo_repository_test.dart` – Pointless test

---

## 🔄 Dependencies & Order of Execution

**Phase 1** (DI fix) → **Phase 2** (flash support) → **Phase 3** (Gallery nav) → **Phase 4** (PhotoViewer) → **Phase 5** (tests) → **Phase 6** (cleanup) → **Phase 7** (validation)

**Rationale:**
- DI fix is standalone and low-risk; do first to unblock other changes
- Flash support requires DI changes (if we inject repository) – do early
- Navigation and controller fixes are UI-only, can be done in any order
- Test rewrites depend on understanding implementations – do after code fixes to avoid merge conflicts
- Cleanup last, to ensure we're not removing something accidentally needed
- Validation at the end ensures everything works

---

## ✅ Acceptance Criteria

- [ ] `flutter analyze` passes with 0 errors, 0 warnings
- [ ] `flutter test` passes with 100% of existing tests + new tests
- [ ] GalleryPage navigation bug fixed (verified manually or via widget test)
- [ ] PhotoViewerPage does not crash on state changes
- [ ] WillPopScope replaced with PopScope
- [ ] PermissionService registered in GetIt and injected
- [ ] Flash toggle hidden/disabled on devices without flash (verified via test/mock)
- [ ] All repository implementation tests actually test implementation (no mocks of SUT)
- [ ] Dead code removed
- [ ] No repository interface tests remain

---

## 📈 Risk Mitigation

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| Breaking existing tests during DI changes | Medium | Medium | Run tests after each DI change; update mocks as needed |
| Flash support detection unreliable on some devices | Low | Low | Fallback to `false` if check fails (already in code) |
| Navigation fix might miss edge cases | Low | Medium | Add comprehensive widget test |
| Repository test rewrites might miss edge cases | Low | Low | Cover success + failure for each method |
| WillPopScope → PopScope behavior differences | Low | Low | Test back button on Android emulator |

---

## 🚀 Next Steps After This Plan

Once critical and high-priority issues are resolved:

1. **Consider extracting magic numbers** to constants (AppDimens)
2. **Add widget tests** for CameraPage, GalleryPage, PhotoViewerPage (coverage)
3. **Address `dart:io` web compatibility** if web is a target (conditional imports)
4. **iOS configuration** (Info.plist permissions) if iOS is needed
5. **Feature work** can proceed with confidence

---

## 📝 Notes for Implementation Agent

- Follow TDD: Write failing tests first where applicable (navigation, flash support UI)
- Commit frequently with conventional commit messages:
  - `fix: prevent duplicate PhotoViewerPage pushes`
  - `fix: register PermissionService in GetIt`
  - `fix: propagate flash support status to CameraReady state`
  - `test: rewrite CameraRepositoryImpl tests to test implementation`
  - `chore: remove dead FileUtils code`
- Run `flutter analyze` and `flutter test` after each logical group of changes
- If any test fails due to DI changes, update the test's `setUpAll(() => initDependencies())` or mock registration accordingly

---

**Plan Status:** Ready for Implementation  
**Plan Location:** `.opencode/plans/critical-high-priority-fixes.md`
