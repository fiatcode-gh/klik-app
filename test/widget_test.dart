import 'package:flutter_test/flutter_test.dart';

import 'package:klik/app.dart';

void main() {
  testWidgets('KlikApp should build without crashing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const KlikApp());
    await tester.pump();

    expect(find.byType(KlikApp), findsOneWidget);
  });
}
