import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera_settings/presentation/widgets/settings_menu_button.dart';

void main() {
  testWidgets('renders an icon and invokes onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SettingsMenuButton(onTap: () => taps++)),
      ),
    );

    expect(find.byIcon(Icons.tune), findsOneWidget);
    await tester.tap(find.byType(SettingsMenuButton));
    expect(taps, 1);
  });
}
