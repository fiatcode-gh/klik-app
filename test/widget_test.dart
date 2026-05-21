import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/app.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    WidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initDependencies();
  });

  testWidgets('KlikApp should build without crashing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const KlikApp());
    await tester.pump();

    expect(find.byType(KlikApp), findsOneWidget);
  });
}
