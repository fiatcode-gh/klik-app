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
