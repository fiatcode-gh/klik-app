import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/app.dart';
import 'package:klik/core/di/injection_container.dart';

void main() {
  setUpAll(() {
    WidgetsFlutterBinding.ensureInitialized();
    initDependencies();
  });

  testWidgets('KlikApp should build without crashing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const KlikApp());
    await tester.pump();

    expect(find.byType(KlikApp), findsOneWidget);
  });
}
