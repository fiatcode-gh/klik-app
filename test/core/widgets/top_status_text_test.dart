import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/widgets/top_status_text.dart';

void main() {
  group('TopStatusController', () {
    test('initial message is null', () {
      final ctl = TopStatusController();
      expect(ctl.message.value, isNull);
    });

    test('show() sets the message', () {
      final ctl = TopStatusController();
      ctl.show('Saved');
      expect(ctl.message.value, 'Saved');
    });

    test('message clears after default timeout', () async {
      final ctl = TopStatusController();
      ctl.show('Saved', duration: const Duration(milliseconds: 50));
      expect(ctl.message.value, 'Saved');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(ctl.message.value, isNull);
    });

    test('successive shows reset the timer', () async {
      final ctl = TopStatusController();
      ctl.show('A', duration: const Duration(milliseconds: 60));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      ctl.show('B', duration: const Duration(milliseconds: 60));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctl.message.value, 'B');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctl.message.value, isNull);
    });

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
  });

  group('TopStatusText widget', () {
    testWidgets('renders the controller message', (tester) async {
      final ctl = TopStatusController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TopStatusText(controller: ctl)),
        ),
      );
      ctl.show('Saved');
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
      // Advance fake time past the default 2s auto-clear timer so no
      // pending timers remain when the binding checks invariants.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('renders nothing when message is null', (tester) async {
      final ctl = TopStatusController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TopStatusText(controller: ctl)),
        ),
      );
      expect(find.text('Saved'), findsNothing);
    });
  });
}
