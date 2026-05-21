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
