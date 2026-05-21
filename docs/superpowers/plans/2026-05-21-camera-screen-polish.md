# Camera Screen Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Three camera-screen polish changes: (1) a leading "Original" chip in the film-style scroller that highlights when no filter is selected, (2) a wider rounded-rectangle shutter button whose radius matches the viewfinder, (3) sustained "Developing…" status in the existing top status text while the capture queue has work in flight.

**Architecture:** No domain model changes. `CameraStyle?` keeps `null` = no filter. `StyleScroller`'s callback widens to nullable and renders a synthetic "Original" chip in front of the enum-driven chips. `SelectStyleEvent.style` becomes nullable; the bloc threads `null` via `state.copyWith(clearStyle: true)`. The shutter button is reshaped by editing the single-consumer `CinematicDecorations.captureButtonGradient()` (circle → rounded rectangle radius 16) and resizing `CaptureButton` to 112×72. `TopStatusController` gains a `setSticky(String?)` layer; its public `message` notifier becomes `transient ?? sticky`. `CaptureQueue` calls a private `_updateDevelopingStatus()` after every state mutation, setting "Developing…" / "Developing N photos…" based on in-flight count.

**Tech Stack:** Flutter (stable via fvm), Dart 3, BLoC, `mocktail`, `bloc_test`, `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-05-21-camera-screen-polish-design.md`.

**Conventions:**
- All `flutter` / `dart` invocations go through `fvm` (project pins `stable` in `.fvmrc`).
- Before every commit, run `fvm dart format .` then `fvm flutter analyze` and resolve any output.
- One conventional-commit per task.

---

## File Structure

**Will be modified:**
- `lib/features/camera_settings/presentation/bloc/camera_settings_event.dart` — widen `SelectStyleEvent.style` to `CameraStyle?`.
- `lib/features/camera_settings/presentation/bloc/camera_settings_bloc.dart` — handle null in `_onSelectStyle` via `copyWith(clearStyle: true)`.
- `lib/features/camera_settings/presentation/widgets/style_scroller.dart` — add leading "Original" chip; widen `onSelected` to `ValueChanged<CameraStyle?>`.
- `lib/features/camera_settings/presentation/widgets/settings_menu_dropdown.dart` — widen `onStyleChanged` to `ValueChanged<CameraStyle?>`.
- `lib/features/camera/presentation/pages/camera_page.dart` — callsite (line 287-288) already passes `s` through unchanged; type just widens.
- `lib/core/theme/cinematic_decorations.dart` — `captureButtonGradient()`: drop `shape: BoxShape.circle`, add `borderRadius: BorderRadius.circular(16)`.
- `lib/features/camera/presentation/widgets/capture_button.dart` — `Container` dimensions 80×80 → 112×72.
- `lib/core/widgets/top_status_text.dart` — add `setSticky(String?)`; rework `message` as a derived notifier of `_transient ?? _sticky`.
- `lib/features/capture_queue/domain/services/capture_queue.dart` — add `_updateDevelopingStatus()`; call after `enqueue` and after each `_transition`.

**Will be modified (tests):**
- `test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart`
- `test/features/camera_settings/presentation/widgets/style_scroller_test.dart`
- `test/core/widgets/top_status_text_test.dart`
- `test/features/capture_queue/domain/services/capture_queue_test.dart`

No new files.

---

## Part 1 — "Original" chip & nullable style selection

### Task 1: Make `SelectStyleEvent.style` nullable and persist `null`

**Files:**
- Modify: `lib/features/camera_settings/presentation/bloc/camera_settings_event.dart:24-30`
- Modify: `lib/features/camera_settings/presentation/bloc/camera_settings_bloc.dart:78-93`
- Test: `test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart`

- [ ] **Step 1: Add a failing test for null persistence**

Append a new `blocTest` inside the existing `main()` group (just before the closing `}`):

```dart
blocTest<CameraSettingsBloc, CameraSettingsState>(
  'SelectStyleEvent(null) clears style and persists null',
  build: () => CameraSettingsBloc(repository: repo),
  seed: () => const CameraSettingsState(style: CameraStyle.s2_02),
  act: (b) => b.add(const SelectStyleEvent(null)),
  expect: () => [const CameraSettingsState()],
  verify: (_) => verify(() => repo.saveStyle(null)).called(1),
);
```

- [ ] **Step 2: Run the test to verify it fails**

```
fvm flutter test test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart --name "SelectStyleEvent(null)"
```

Expected: COMPILATION FAILURE — `SelectStyleEvent(null)` is invalid because `style` is non-nullable.

- [ ] **Step 3: Widen the event field to nullable**

Replace lines 24-30 of `lib/features/camera_settings/presentation/bloc/camera_settings_event.dart`:

```dart
class SelectStyleEvent extends CameraSettingsEvent {
  final CameraStyle? style;
  const SelectStyleEvent(this.style);

  @override
  List<Object?> get props => [style];
}
```

- [ ] **Step 4: Thread null through the bloc handler**

Replace the body of `_onSelectStyle` in `lib/features/camera_settings/presentation/bloc/camera_settings_bloc.dart` (lines 78-93):

```dart
Future<void> _onSelectStyle(
  SelectStyleEvent event,
  Emitter<CameraSettingsState> emit,
) async {
  if (!state.format.supportsStyleApplication) return;
  final result = await repository.saveStyle(event.style);
  result.fold(
    (failure) => developer.log(
      'CameraSettingsBloc: saveStyle failed',
      name: 'klik.camera_settings',
      error: failure.message,
    ),
    (_) {},
  );
  emit(
    event.style == null
        ? state.copyWith(clearStyle: true)
        : state.copyWith(style: event.style),
  );
}
```

- [ ] **Step 5: Run the new test and verify it passes**

```
fvm flutter test test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart
```

Expected: all tests PASS (including the existing 5 + the new null-clears test).

- [ ] **Step 6: Format, analyze, commit**

```
fvm dart format .
fvm flutter analyze
git add lib/features/camera_settings/presentation/bloc/camera_settings_event.dart \
        lib/features/camera_settings/presentation/bloc/camera_settings_bloc.dart \
        test/features/camera_settings/presentation/bloc/camera_settings_bloc_test.dart
git commit -m "refactor(camera_settings): make SelectStyleEvent.style nullable"
```

---

### Task 2: Add "Original" leading chip to `StyleScroller`

**Files:**
- Modify: `lib/features/camera_settings/presentation/widgets/style_scroller.dart`
- Test: `test/features/camera_settings/presentation/widgets/style_scroller_test.dart`

- [ ] **Step 1: Write failing widget tests for the Original chip**

Replace the entire body of `test/features/camera_settings/presentation/widgets/style_scroller_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/presentation/widgets/style_scroller.dart';

void main() {
  testWidgets('renders Original chip plus all 5 styles', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StyleScroller(
            selected: CameraStyle.s1_01,
            enabled: true,
            onSelected: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Original'), findsOneWidget);
    for (final style in CameraStyle.values) {
      expect(find.text(style.displayName), findsOneWidget);
    }
  });

  testWidgets('tapping a LUT chip reports that style', (tester) async {
    CameraStyle? captured;
    var called = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StyleScroller(
            selected: null,
            enabled: true,
            onSelected: (s) {
              captured = s;
              called = true;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('S2 02'));
    expect(called, isTrue);
    expect(captured, CameraStyle.s2_02);
  });

  testWidgets('tapping Original reports null', (tester) async {
    CameraStyle? captured = CameraStyle.s1_01;
    var called = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StyleScroller(
            selected: CameraStyle.s1_01,
            enabled: true,
            onSelected: (s) {
              captured = s;
              called = true;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Original'));
    expect(called, isTrue);
    expect(captured, isNull);
  });

  testWidgets('does not invoke onSelected when disabled', (tester) async {
    var called = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StyleScroller(
            selected: null,
            enabled: false,
            onSelected: (_) => called = true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Original'));
    await tester.tap(find.text('S1 01'));
    expect(called, isFalse);
  });
}
```

- [ ] **Step 2: Run tests, verify they fail**

```
fvm flutter test test/features/camera_settings/presentation/widgets/style_scroller_test.dart
```

Expected: COMPILATION FAILURE — `onSelected: (s) { captured = s; }` typed as `(CameraStyle?)` can't satisfy `ValueChanged<CameraStyle>`; "Original" text not found.

- [ ] **Step 3: Replace `StyleScroller` to widen callback and add the Original chip**

Replace the entire body of `lib/features/camera_settings/presentation/widgets/style_scroller.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class StyleScroller extends StatelessWidget {
  final CameraStyle? selected;
  final bool enabled;
  final ValueChanged<CameraStyle?> onSelected;

  const StyleScroller({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    // Synthetic leading "Original" chip + the enum-driven chips.
    final itemCount = CameraStyle.values.length + 1;

    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: itemCount,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            if (i == 0) {
              return _chip(
                label: 'Original',
                isSelected: selected == null,
                onTap: () => onSelected(null),
              );
            }
            final style = CameraStyle.values[i - 1];
            return _chip(
              label: style.displayName,
              isSelected: style == selected,
              onTap: () => onSelected(style),
            );
          },
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            label,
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

- [ ] **Step 4: Run the widget tests, verify they pass**

```
fvm flutter test test/features/camera_settings/presentation/widgets/style_scroller_test.dart
```

Expected: all 4 tests PASS.

- [ ] **Step 5: Format, analyze, commit**

```
fvm dart format .
fvm flutter analyze
git add lib/features/camera_settings/presentation/widgets/style_scroller.dart \
        test/features/camera_settings/presentation/widgets/style_scroller_test.dart
git commit -m "feat(camera_settings): add 'Original' chip to StyleScroller"
```

---

### Task 3: Widen `SettingsMenuDropdown.onStyleChanged` and camera_page callsite

**Files:**
- Modify: `lib/features/camera_settings/presentation/widgets/settings_menu_dropdown.dart:16`
- Modify: `lib/features/camera/presentation/pages/camera_page.dart:287-288`

There is no widget test for `SettingsMenuDropdown`; the change is mechanical type-widening. Compilation passing is the test.

- [ ] **Step 1: Widen the callback type in the dropdown**

In `lib/features/camera_settings/presentation/widgets/settings_menu_dropdown.dart`, change line 16:

```dart
  final ValueChanged<CameraStyle?> onStyleChanged;
```

(was `ValueChanged<CameraStyle>`).

- [ ] **Step 2: Confirm the camera_page callsite still type-checks**

Open `lib/features/camera/presentation/pages/camera_page.dart` and verify lines 287-288 remain:

```dart
                onStyleChanged: (s) =>
                    context.read<CameraSettingsBloc>().add(SelectStyleEvent(s)),
```

Now that `SelectStyleEvent.style` is `CameraStyle?` (Task 1) and `onStyleChanged` is `ValueChanged<CameraStyle?>` (this task), `s` infers as `CameraStyle?` and the callsite type-checks unchanged.

- [ ] **Step 3: Run analyze + the full app test suite to confirm no callsites broke**

```
fvm flutter analyze
fvm flutter test
```

Expected: no analyzer errors; all tests PASS.

- [ ] **Step 4: Format, commit**

```
fvm dart format .
git add lib/features/camera_settings/presentation/widgets/settings_menu_dropdown.dart \
        lib/features/camera/presentation/pages/camera_page.dart
git commit -m "refactor(camera_settings): widen onStyleChanged to nullable"
```

(The `camera_page.dart` file may be untouched if `dart format` made no changes — that's fine; only stage what changed.)

---

## Part 2 — Shutter button reshape

### Task 4: Reshape shutter from 80×80 circle to 112×72 rounded rectangle

**Files:**
- Modify: `lib/core/theme/cinematic_decorations.dart:95-121`
- Modify: `lib/features/camera/presentation/widgets/capture_button.dart:54-58`

No existing test for `CaptureButton`. The change is visual; verification is via the manual smoke step in the final task plus `flutter analyze` passing.

- [ ] **Step 1: Reshape the decoration**

In `lib/core/theme/cinematic_decorations.dart`, replace the `captureButtonGradient()` method (lines 95-121) with:

```dart
  /// Metallic capture button effect — rounded rectangle matching viewfinder radius.
  static BoxDecoration captureButtonGradient() {
    return BoxDecoration(
      gradient: RadialGradient(
        center: const Alignment(-0.3, -0.3),
        radius: 0.8,
        colors: [
          AppColors.primaryLight,
          AppColors.primary,
          AppColors.primaryDark,
        ],
        stops: const [0.0, 0.5, 1.0],
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.4),
          blurRadius: 15,
          spreadRadius: 2,
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.3),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
```

(Removed `shape: BoxShape.circle`; added `borderRadius: BorderRadius.circular(16)`.)

- [ ] **Step 2: Resize the button container**

In `lib/features/camera/presentation/widgets/capture_button.dart`, change lines 54-58 from:

```dart
        child: Container(
          width: 80,
          height: 80,
          decoration: CinematicDecorations.captureButtonGradient(),
        ),
```

to:

```dart
        child: Container(
          width: 112,
          height: 72,
          decoration: CinematicDecorations.captureButtonGradient(),
        ),
```

- [ ] **Step 3: Run analyze + the full test suite**

```
fvm flutter analyze
fvm flutter test
```

Expected: no analyzer errors; all tests PASS (none reference shutter dimensions or the decoration's shape).

- [ ] **Step 4: Format, commit**

```
fvm dart format .
git add lib/core/theme/cinematic_decorations.dart \
        lib/features/camera/presentation/widgets/capture_button.dart
git commit -m "feat(camera): reshape shutter to 112x72 rounded rectangle"
```

---

## Part 3 — Developing-progress status

### Task 5: Add sticky layer to `TopStatusController`

**Files:**
- Modify: `lib/core/widgets/top_status_text.dart`
- Test: `test/core/widgets/top_status_text_test.dart`

- [ ] **Step 1: Add failing tests for the sticky layer**

Append the following test cases inside the existing `group('TopStatusController', ...)` block in `test/core/widgets/top_status_text_test.dart`, before the closing `});` of that group:

```dart
    test('setSticky() sets the message', () {
      final ctl = TopStatusController();
      ctl.setSticky('Developing…');
      expect(ctl.message.value, 'Developing…');
    });

    test('transient show() wins over sticky while active', () async {
      final ctl = TopStatusController();
      ctl.setSticky('Developing…');
      ctl.show('Saved', duration: const Duration(milliseconds: 50));
      expect(ctl.message.value, 'Saved');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(ctl.message.value, 'Developing…');
    });

    test('clearing sticky while transient active still surfaces transient', () {
      final ctl = TopStatusController();
      ctl.setSticky('Developing…');
      ctl.show('Saved', duration: const Duration(seconds: 5));
      ctl.setSticky(null);
      expect(ctl.message.value, 'Saved');
    });

    test('setSticky(null) with no transient clears the message', () {
      final ctl = TopStatusController();
      ctl.setSticky('Developing…');
      expect(ctl.message.value, 'Developing…');
      ctl.setSticky(null);
      expect(ctl.message.value, isNull);
    });
```

- [ ] **Step 2: Run tests to verify they fail**

```
fvm flutter test test/core/widgets/top_status_text_test.dart
```

Expected: COMPILATION FAILURE — `setSticky` method does not exist.

- [ ] **Step 3: Implement the sticky layer**

Replace the entire `TopStatusController` class in `lib/core/widgets/top_status_text.dart` (lines 5-23):

```dart
class TopStatusController {
  /// Public, derived: `_transient ?? _sticky`. Widgets listen here only.
  final ValueNotifier<String?> message = ValueNotifier(null);

  String? _transient;
  String? _sticky;
  Timer? _clearTimer;

  static const Duration defaultDuration = Duration(seconds: 2);

  void show(String text, {Duration duration = defaultDuration}) {
    _clearTimer?.cancel();
    _transient = text;
    _recompute();
    _clearTimer = Timer(duration, () {
      _transient = null;
      _recompute();
    });
  }

  /// Sustained background status — no auto-clear. Pass `null` to clear it.
  /// Transient messages from [show] still take precedence while they're active.
  void setSticky(String? text) {
    _sticky = text;
    _recompute();
  }

  void _recompute() {
    message.value = _transient ?? _sticky;
  }

  void dispose() {
    _clearTimer?.cancel();
    message.dispose();
  }
}
```

The `TopStatusText` widget below this class is unchanged — it still binds to `controller.message`.

- [ ] **Step 4: Run tests, verify all pass**

```
fvm flutter test test/core/widgets/top_status_text_test.dart
```

Expected: all tests PASS (the original 4 + 4 new sticky tests).

- [ ] **Step 5: Format, analyze, commit**

```
fvm dart format .
fvm flutter analyze
git add lib/core/widgets/top_status_text.dart \
        test/core/widgets/top_status_text_test.dart
git commit -m "feat(top-status): add sticky layer for sustained status"
```

---

### Task 6: Drive sticky from `CaptureQueue`

**Files:**
- Modify: `lib/features/capture_queue/domain/services/capture_queue.dart`
- Test: `test/features/capture_queue/domain/services/capture_queue_test.dart`

- [ ] **Step 1: Add failing tests for the developing status**

Append the following tests inside `main()` in `test/features/capture_queue/domain/services/capture_queue_test.dart`, just before the closing `}` of `main()`. They cover singular, plural, drain-to-null, and error-clearing behavior.

```dart
  test('singular in-flight sets sticky to "Developing…"', () async {
    final styleCompleter = Completer<Either<Failure, String>>();
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) => styleCompleter.future);
    when(
      () => savePhoto(any()),
    ).thenAnswer((_) async => right('/dcim/Klik/img1.jpg'));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: null);

    await pumpUntil(
      () =>
          queue.listenable.value.latest?.state == QueuedCaptureState.styling,
    );

    verify(() => topStatusController.setSticky('Developing…')).called(1);

    styleCompleter.complete(right('/tmp/styled.jpg'));
    await pumpUntil(
      () =>
          queue.listenable.value.latest?.state ==
          QueuedCaptureState.completed,
    );

    verify(() => topStatusController.setSticky(null)).called(1);
  });

  test('plural in-flight sets sticky to "Developing N photos…"', () async {
    final firstStyleCompleter = Completer<Either<Failure, String>>();
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((inv) {
      final path = inv.namedArguments[#jpegPath] as String;
      if (path == '/tmp/r1.jpg') return firstStyleCompleter.future;
      return Future.value(right('/tmp/styled.jpg'));
    });
    when(
      () => savePhoto(any()),
    ).thenAnswer((_) async => right('/dcim/Klik/img.jpg'));

    queue.enqueue(rawJpegPath: '/tmp/r1.jpg', style: null);
    queue.enqueue(rawJpegPath: '/tmp/r2.jpg', style: null);
    queue.enqueue(rawJpegPath: '/tmp/r3.jpg', style: null);

    // After the third enqueue, three captures are in flight (1 styling + 2 pending).
    await Future<void>.delayed(const Duration(milliseconds: 50));
    verify(
      () => topStatusController.setSticky('Developing 3 photos…'),
    ).called(1);

    firstStyleCompleter.complete(right('/tmp/styled-1.jpg'));
    await pumpUntil(
      () => queue.listenable.value.captures.every(
        (c) => c.state == QueuedCaptureState.completed,
      ),
    );

    verify(() => topStatusController.setSticky(null)).called(1);
  });

  test('style failure on lone capture clears sticky', () async {
    when(
      () => applyStyle(
        jpegPath: any(named: 'jpegPath'),
        style: any(named: 'style'),
      ),
    ).thenAnswer((_) async => left(CameraFailure(message: 'shader bork')));

    queue.enqueue(rawJpegPath: '/tmp/raw.jpg', style: null);

    await pumpUntil(
      () =>
          queue.listenable.value.latest?.state == QueuedCaptureState.failed,
    );

    // Transient error toast still fires (existing behavior).
    verify(() => topStatusController.show("Couldn't apply style")).called(1);
    // Sticky must end at null because the failed capture is no longer in flight.
    verify(() => topStatusController.setSticky(null)).called(1);
  });
```

- [ ] **Step 2: Run the tests to verify they fail**

```
fvm flutter test test/features/capture_queue/domain/services/capture_queue_test.dart
```

Expected: tests FAIL — `setSticky` was never called on the mock.

- [ ] **Step 3: Implement `_updateDevelopingStatus()` and call it from mutations**

In `lib/features/capture_queue/domain/services/capture_queue.dart`:

(a) Add the helper method at the bottom of the class, just above `dispose()`:

```dart
  void _updateDevelopingStatus() {
    final inFlight = _state.value.captures
        .where(
          (c) =>
              c.state == QueuedCaptureState.pending ||
              c.state == QueuedCaptureState.styling,
        )
        .length;
    if (inFlight == 0) {
      _topStatusController.setSticky(null);
    } else if (inFlight == 1) {
      _topStatusController.setSticky('Developing…');
    } else {
      _topStatusController.setSticky('Developing $inFlight photos…');
    }
  }
```

(b) Call it after the state mutation in `enqueue` — add the call right before `unawaited(_drainLoop());`:

```dart
    _state.value = CaptureQueueState(
      captures: [..._state.value.captures, capture],
    );
    _updateDevelopingStatus();
    unawaited(_drainLoop());
    return id;
```

(c) Call it after the state mutation in `_transition` — append at the end of `_transition`:

```dart
  void _transition(
    String id, {
    required QueuedCaptureState state,
    String? styledJpegPath,
    String? savedFilePath,
  }) {
    final updated = _state.value.captures.map((c) {
      if (c.id != id) return c;
      return c.copyWith(
        state: state,
        styledJpegPath: styledJpegPath,
        savedFilePath: savedFilePath,
      );
    }).toList();
    _state.value = CaptureQueueState(captures: updated);
    _updateDevelopingStatus();
  }
```

- [ ] **Step 4: Run the queue tests, verify they pass**

```
fvm flutter test test/features/capture_queue/domain/services/capture_queue_test.dart
```

Expected: all tests PASS (original 7 + 3 new sticky tests).

Note on existing tests: each call to `_transition` and `enqueue` now invokes `_topStatusController.setSticky(...)`. The existing `verifyNever(() => topStatusController.show(any()))` assertions target `show`, not `setSticky`, so they remain correct. No existing test asserts strict ordering of `setSticky` calls.

- [ ] **Step 5: Format, analyze, commit**

```
fvm dart format .
fvm flutter analyze
git add lib/features/capture_queue/domain/services/capture_queue.dart \
        test/features/capture_queue/domain/services/capture_queue_test.dart
git commit -m "feat(capture_queue): surface developing status in top status text"
```

---

## Part 4 — Final verification

### Task 7: Full project verification

- [ ] **Step 1: Run the entire test suite**

```
fvm flutter test
```

Expected: ALL tests PASS, no skipped tests unaccounted for.

- [ ] **Step 2: Project-wide format check (matches CI)**

```
fvm dart format --set-exit-if-changed .
```

Expected: exit 0 — no files needed formatting.

If the command reports changes, run `fvm dart format .` to apply, stage the affected files, and create a follow-up `chore: dart format` commit.

- [ ] **Step 3: Static analysis**

```
fvm flutter analyze
```

Expected: `No issues found!`.

- [ ] **Step 4: Manual smoke on a real device**

(This is the only step that can't be automated — the visual changes need eyes.)

Launch the app via `fvm flutter run -d <android-device-id>` and verify:

1. **Original chip + default highlight.**
   - Open the settings dropdown (top-right gear).
   - On a fresh install / wiped prefs: the "Original" chip is leading and highlighted (white background, black text); preview shows the unfiltered camera feed.
   - Tap "S1 01" → "S1 01" highlights, preview shows LUT applied. Tap "Original" → preview returns to unfiltered, "Original" highlights again.
   - Switch format to RAW (if exposed) → scroller dims with "Original" included; tapping does nothing.
2. **Reshape: shutter button.**
   - The shutter is a wider rounded rectangle (112×72), corner radius matches the viewfinder's, the radial amber gradient and amber/black drop-shadows are preserved.
   - Idle pulse still runs.
   - During capture the button shrinks (0.85×) then restores.
3. **Developing status.**
   - Single tap → "Developing…" appears at the top, then disappears when the photo lands in the gallery thumbnail.
   - Three quick taps → "Developing 3 photos…", counting down as each finishes, then disappears.
   - Force-fail path (e.g. by toggling airplane mode if save needs it, or via a temporary patch) → the transient "Couldn't apply style" / "Couldn't save photo" interrupts for ~2s, then "Developing…" reappears if more captures remain, otherwise clears.

- [ ] **Step 5: Final commit (if anything changed during smoke testing)**

If the smoke surfaces an issue, fix it as its own commit. Otherwise this task ends here without a commit.

---

## Self-Review Notes (for the executor)

- The plan touches both production and test files in every code-changing task — TDD discipline.
- Each task commits independently with a Conventional Commit prefix.
- No task references unfinished work from a later task; ordering is bottom-up (event → bloc → widget → callsite, then theme → button, then controller → queue).
- All commands assume the repo root as cwd. Don't `cd` into subdirectories; use full paths.
