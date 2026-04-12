# Migration Plan: dartz → fpdart

**Project**: Klik App (Flutter + BLoC + Clean Architecture)  
**Date**: 2026-04-11  
**Status**: Ready for Execution  

---

## Executive Summary

Replace `dartz` (^0.10.1) with `fpdart` (latest compatible) across the codebase. The migration involves updating imports and replacing `Left`/`Right` constructors with `left()`/`right()` factory methods. Only `Either` is currently used; no other `dartz` features.

**Scope**: 35 files total (~20 lib + ~15 test) + 1 dependency change.

---

## Current State Analysis

### dartz Usage Pattern
- **Only feature used**: `Either<Failure, T>` for error handling in repositories/use cases
- **Architecture**: Clean Architecture + BLoC with GetIt DI
- **Pattern**: All async operations return `Future<Either<Failure, T>>`
- **BLoC handling**: `result.fold((failure) => errorState, (_) => successState)`
- **Tests**: Mocking with `Left()`/`Right()` constructors

### Files Using dartz (35 total)
**Library files (20)**:
- `lib/core/errors/failures.dart` (imports dartz)
- `lib/features/camera/domain/repositories/camera_repository.dart`
- `lib/features/camera/data/repositories/camera_repository_impl.dart`
- `lib/features/camera/data/datasources/camera_local_data_source.dart`
- `lib/features/camera/domain/usecases/initialize_camera.dart`
- `lib/features/camera/domain/usecases/capture_photo.dart`
- `lib/features/camera/domain/usecases/set_flash_mode.dart`
- `lib/features/camera/domain/usecases/dispose_camera.dart`
- `lib/features/camera/presentation/bloc/camera_bloc.dart`
- `lib/features/gallery/domain/repositories/gallery_repository.dart`
- `lib/features/gallery/domain/repositories/photo_repository.dart`
- `lib/features/gallery/data/repositories/gallery_repository_impl.dart`
- `lib/features/gallery/data/repositories/photo_repository_impl.dart`
- `lib/features/gallery/data/datasources/gallery_local_data_source.dart`
- `lib/features/gallery/domain/usecases/get_photos.dart`
- `lib/features/gallery/domain/usecases/delete_photos.dart`
- `lib/features/gallery/domain/usecases/save_photo.dart`
- `lib/features/gallery/domain/usecases/get_photo_metadata.dart`
- `lib/features/gallery/domain/usecases/share_photo.dart`
- `lib/features/gallery/domain/usecases/copy_photo_to_clipboard.dart`
- `lib/features/gallery/presentation/bloc/gallery_bloc.dart`

**Test files (15)**:
- `test/features/camera/domain/repositories/camera_repository_test.dart`
- `test/features/camera/data/repositories/camera_repository_impl_test.dart`
- `test/features/camera/domain/usecases/initialize_camera_test.dart`
- `test/features/camera/domain/usecases/capture_photo_test.dart`
- `test/features/camera/domain/usecases/set_flash_mode_test.dart`
- `test/features/camera/presentation/bloc/camera_bloc_test.dart`
- `test/features/gallery/domain/repositories/gallery_repository_test.dart`
- `test/features/gallery/domain/repositories/photo_repository_test.dart`
- `test/features/gallery/data/repositories/gallery_repository_impl_test.dart`
- `test/features/gallery/data/repositories/photo_repository_impl_test.dart`
- `test/features/gallery/domain/usecases/get_photos_test.dart`
- `test/features/gallery/domain/usecases/delete_photos_test.dart`
- `test/features/gallery/domain/usecases/save_photo_test.dart`
- `test/features/gallery/domain/usecases/get_photo_metadata_test.dart`
- `test/features/gallery/domain/usecases/copy_photo_to_clipboard_test.dart`
- `test/features/gallery/domain/usecases/share_photo_test.dart`
- `test/features/gallery/presentation/bloc/gallery_bloc_test.dart`

---

## Key Differences: dartz vs fpdart

| Aspect | dartz | fpdart |
|--------|-------|--------|
| Import | `package:dartz/dartz.dart` | `package:fpdart/fpdart.dart` |
| Left constructor | `Left(value)` | `left(value)` (factory) |
| Right constructor | `Right(value)` | `right(value)` (factory) |
| fold | `either.fold((l) => ..., (r) => ...)` | identical |
| Null handling | `Right(null)` allowed | `right(null)` allowed |
| Equatable | Either extends Equatable | Either extends Equatable |

**Breaking change**: `Left`/`Right` are classes in dartz; `left()`/`right()` are factory constructors in fpdart. All instantiation must change.

---

## Migration Strategy

### Phase 1: Preparation
1.1. Check latest `fpdart` version compatible with Flutter 3.11.4/Dart 3.11.4  
1.2. Create git branch: `migrate/dartz-to-fpdart`  
1.3. Ensure all tests pass on current state (baseline)

### Phase 2: Dependency Update
2.1. Update `pubspec.yaml`: replace `dartz: ^0.10.1` with `fpdart: ^0.5.0` (or latest)  
2.2. Run `flutter pub get`

### Phase 3: Core Infrastructure
3.1. Update `lib/core/errors/failures.dart` (only import change)  
3.2. Update domain repository interfaces (3 files):
- `lib/features/camera/domain/repositories/camera_repository.dart`
- `lib/features/gallery/domain/repositories/gallery_repository.dart`
- `lib/features/gallery/domain/repositories/photo_repository.dart`

### Phase 4: Data Layer
4.1. Update data sources (2 files):
- `lib/features/camera/data/datasources/camera_local_data_source.dart`
- `lib/features/gallery/data/datasources/gallery_local_data_source.dart`
  - Change import to `fpdart`
  - Replace `Left(...)` → `left(...)`
  - Replace `Right(...)` → `right(...)`

4.2. Update repository implementations (3 files):
- `lib/features/camera/data/repositories/camera_repository_impl.dart`
- `lib/features/gallery/data/repositories/gallery_repository_impl.dart`
- `lib/features/gallery/data/repositories/photo_repository_impl.dart`
  - Change import to `fpdart`
  - No `Left`/`Right` usage in these files (just pass-through), but verify

### Phase 5: Domain Layer
5.1. Update all use cases (9 files):
- Camera (4): `initialize_camera.dart`, `capture_photo.dart`, `set_flash_mode.dart`, `dispose_camera.dart`
- Gallery (6): `get_photos.dart`, `delete_photos.dart`, `save_photo.dart`, `get_photo_metadata.dart`, `share_photo.dart`, `copy_photo_to_clipboard.dart`
  - Change import to `fpdart` (no constructor changes, use cases just pass through)

### Phase 6: Presentation Layer
6.1. Update BLoC files (2 files):
- `lib/features/camera/presentation/bloc/camera_bloc.dart`
- `lib/features/gallery/presentation/bloc/gallery_bloc.dart`
  - Change import to `fpdart`
  - BLoC logic uses `fold`, no `Left`/`Right` instantiation, so only import changes

6.2. Check other presentation widgets/pages for `dartz` imports (unlikely but verify)

### Phase 7: Test Suite
7.1. Update repository tests (6 files):
- `test/features/camera/domain/repositories/camera_repository_test.dart`
- `test/features/camera/data/repositories/camera_repository_impl_test.dart`
- `test/features/gallery/domain/repositories/gallery_repository_test.dart`
- `test/features/gallery/domain/repositories/photo_repository_test.dart`
- `test/features/gallery/data/repositories/gallery_repository_impl_test.dart`
- `test/features/gallery/data/repositories/photo_repository_impl_test.dart`
  - Change import to `fpdart`
  - Replace `Left(...)` → `left(...)`
  - Replace `Right(...)` → `right(...)`

7.2. Update use case tests (8 files):
- Camera (3): `initialize_camera_test.dart`, `capture_photo_test.dart`, `set_flash_mode_test.dart`
- Gallery (5): `get_photos_test.dart`, `delete_photos_test.dart`, `save_photo_test.dart`, `get_photo_metadata_test.dart`, `copy_photo_to_clipboard_test.dart`, `share_photo_test.dart`
  - Change import to `fpdart`
  - Replace `Left(...)` → `left(...)`
  - Replace `Right(...)` → `right(...)`

7.3. Update BLoC tests (2 files):
- `test/features/camera/presentation/bloc/camera_bloc_test.dart`
- `test/features/gallery/presentation/bloc/gallery_bloc_test.dart`
  - Change import to `fpdart`
  - Replace `Left(...)` → `left(...)`
  - Replace `Right(...)` → `right(...)`

7.4. Update remaining tests (if any):
- `test/core/errors/failures_test.dart` (check for Either usage)
- `test/features/gallery/domain/utils/photo_sort_utils_test.dart`
- `test/widget_test.dart`

### Phase 8: Verification
8.1. Run `flutter analyze` - fix any remaining `dartz` references  
8.2. Run `flutter test` - all tests must pass  
8.3. Run `dart format .`  
8.4. Final grep: `grep -r "dartz" lib/ test/` should return nothing

---

## Detailed Task Execution Order

To minimize merge conflicts and ensure smooth progression:

1. **Dependency update first** (pubspec.yaml + flutter pub get)
2. **Core layer** (errors, domain repositories)
3. **Data layer** (data sources, repository impls)
4. **Domain layer** (use cases)
5. **Presentation layer** (BLoCs)
6. **Test suite** (mirror the same order: repository tests → use case tests → BLoC tests)
7. **Verification**

---

## Dependencies Between Tasks

- **Phase 2** must precede all others (dependency must be available)
- **Phase 3** (domain repos) must precede **Phase 4** (data layer implementations)
- **Phase 4** must precede **Phase 5** (use cases depend on repos)
- **Phase 5** must precede **Phase 6** (BLoCs depend on use cases)
- **Phase 6** must precede **Phase 7** (tests depend on implementation)
- **Phase 7** must precede **Phase 8** (tests verify implementation)

---

## Rollback Plan

If migration fails:
1. Revert to git branch before migration
2. Run `flutter pub get` to restore `dartz`
3. All code should compile as before

---

## Success Criteria

- [ ] `pubspec.yaml` contains `fpdart` instead of `dartz`
- [ ] Zero `import 'package:dartz/dartz.dart';` references in codebase
- [ ] All `Left(...)` replaced with `left(...)`
- [ ] All `Right(...)` replaced with `right(...)`
- [ ] `flutter analyze` passes with no errors/warnings related to Either
- [ ] `flutter test` passes 100% of tests
- [ ] Code formatted with `dart format .`

---

## Notes for Build Agent

- **No code generation**: This project does not use `build_runner`; all changes are manual find-replace
- **GetIt DI**: No changes needed to `injection_container.dart` (only types change, registration stays same)
- **BLoC states**: No changes to state classes; they don't use Either directly
- **Equatable**: `Either` from fpdart also extends Equatable, so equality tests remain valid
- **Null values**: `Right(null)` is valid in both libraries; ensure `right(null)` is used where needed
- **Testing**: Mocktail mocks don't need changes; they mock interfaces, not constructors

---

## Estimated Impact

- **Files to modify**: ~36 (35 code + 1 pubspec)
- **Lines changed**: ~100-150 (mostly import statements and Left/Right replacements)
- **Risk**: Low (straightforward type substitution, well-tested codebase)
- **Time**: ~1-2 hours for careful migration + testing

---

**Plan prepared for execution by build agent.**