import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/presentation/widgets/film_emulation_preview.dart';

void main() {
  testWidgets('renders child unmodified when style is null', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FilmEmulationPreview(
            style: null,
            child: const Text('preview-content'),
          ),
        ),
      ),
    );
    expect(find.text('preview-content'), findsOneWidget);
  });

  testWidgets(
    'renders child during initial load when style is set but assets unloaded',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FilmEmulationPreview(
              style: CameraStyle.s1_01,
              child: Text('preview-content'),
            ),
          ),
        ),
      );
      // The widget calls FragmentProgram.fromAsset async; in widget tests it
      // typically fails or never resolves. Either way, the child should still
      // be visible while assets are unloaded.
      expect(find.text('preview-content'), findsOneWidget);
    },
  );
}
