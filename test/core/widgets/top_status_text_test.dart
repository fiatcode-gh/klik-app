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
      // Cancel timers (transient + deferred sticky clear) so the test runner
      // does not complain about pending timers after this synchronous test ends.
      ctl.dispose();
    });

    test('setSticky(null) defers the clear within the 1s floor', () async {
      final ctl = TopStatusController();
      ctl.setSticky('Developing…');
      expect(ctl.message.value, 'Developing…');
      ctl.setSticky(null);
      // Immediately after requesting clear, the message is still visible
      // because the 1s minimum has not yet elapsed.
      expect(ctl.message.value, 'Developing…');
      // After the floor passes the deferred timer fires and clears it.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(ctl.message.value, isNull);
    });

    test(
      'sticky cleared after 1s minimum even if asked to clear immediately',
      () async {
        final ctl = TopStatusController();
        ctl.setSticky('Processing…');
        expect(ctl.message.value, 'Processing…');
        ctl.setSticky(null); // request clear immediately
        // Still visible because floor has not elapsed.
        expect(ctl.message.value, 'Processing…');
        // Past the floor: should be gone.
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        expect(ctl.message.value, isNull);
      },
    );

    test('new setSticky cancels pending clear timer', () async {
      final ctl = TopStatusController();
      // T=0: 'A' becomes visible; floor clock starts.
      ctl.setSticky('A');
      ctl.setSticky(null); // T≈0: schedule deferred clear for ~1s
      await Future<void>.delayed(const Duration(milliseconds: 100));
      // T≈100ms: re-set before the timer fires; pending clear is cancelled.
      ctl.setSticky('B');
      // Still in the same continuous visibility block — _stickyShownAt was not
      // reset because 'A' was still active. 'B' is visible now.
      expect(ctl.message.value, 'B');
      // Wait just past the 1s floor from T=0. The cancelled timer must NOT
      // fire; 'B' should still be visible because we cancelled it.
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      // T≈1100ms: well past the original 1s floor. No stale timer should have
      // cleared the message; it stays until setSticky(null) is called again.
      expect(ctl.message.value, 'B');
      // Now explicitly clear. Floor from T=0 is already met, so this clears
      // immediately (elapsed ≈ 1100ms >= 1000ms).
      ctl.setSticky(null);
      expect(ctl.message.value, isNull);
    });

    test('setSticky(null) when no sticky is set is a no-op', () {
      final ctl = TopStatusController();
      ctl.setSticky(null);
      expect(ctl.message.value, isNull);
      // dispose() must not throw — no pending timers were created.
      ctl.dispose();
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
