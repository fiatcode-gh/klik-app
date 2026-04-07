import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';

void main() {
  group('FlashMode', () {
    test('should cycle through modes in order: off -> on -> auto -> off', () {
      expect(FlashMode.off.next(), FlashMode.on);
      expect(FlashMode.on.next(), FlashMode.auto);
      expect(FlashMode.auto.next(), FlashMode.off);
    });

    test('should have three values', () {
      expect(FlashMode.values.length, 3);
    });

    test('should have correct order', () {
      expect(FlashMode.values.first, FlashMode.off);
      expect(FlashMode.values.last, FlashMode.auto);
    });
  });
}
