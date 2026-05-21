import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:klik/features/camera_settings/presentation/widgets/settings_menu_dropdown.dart';

void main() {
  testWidgets('renders Format and Style sections with current selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsMenuDropdown(
            state: const CameraSettingsState(
              format: CaptureFormat.jpeg,
              style: CameraStyle.s1_01,
            ),
            onFormatChanged: (_) {},
            onStyleChanged: (_) {},
            onDismiss: () {},
            topInset: 60,
            rightInset: 8,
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
          body: SettingsMenuDropdown(
            state: const CameraSettingsState(format: CaptureFormat.raw),
            onFormatChanged: (_) {},
            onStyleChanged: (s) => attempted = s,
            onDismiss: () {},
            topInset: 60,
            rightInset: 8,
          ),
        ),
      ),
    );

    await tester.tap(find.text('S1 01'));
    expect(attempted, isNull);
  });

  testWidgets('tapping outside the card invokes onDismiss', (tester) async {
    var dismissed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsMenuDropdown(
            state: const CameraSettingsState(),
            onFormatChanged: (_) {},
            onStyleChanged: (_) {},
            onDismiss: () => dismissed++,
            topInset: 60,
            rightInset: 8,
          ),
        ),
      ),
    );

    // Tap near the bottom-left, far from the card.
    // The test viewport is 800×600; the card is anchored top-right,
    // so Offset(10, 500) reliably lands on the scrim, not the card.
    await tester.tapAt(const Offset(10, 500));
    expect(dismissed, 1);
  });
}
