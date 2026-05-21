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

  testWidgets('disabled formats do not invoke onChanged and show soon label', (
    tester,
  ) async {
    CaptureFormat? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormatToggle(
            value: CaptureFormat.jpeg,
            onChanged: (f) => selected = f,
            disabledFormats: const {CaptureFormat.raw},
          ),
        ),
      ),
    );

    expect(find.text('JPEG'), findsOneWidget);
    expect(find.text('RAW'), findsOneWidget);
    expect(find.text('soon'), findsOneWidget);

    await tester.tap(find.text('RAW'));
    expect(selected, isNull);
  });
}
