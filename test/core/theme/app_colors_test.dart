import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/theme/app_colors.dart';

void main() {
  group('AppColors', () {
    test('should have primary color defined', () {
      expect(AppColors.primary, isNotNull);
    });

    test('should have capture button colors defined', () {
      expect(AppColors.captureButton, isNotNull);
      expect(AppColors.captureButtonPressed, isNotNull);
    });

    test('should have flash mode colors defined', () {
      expect(AppColors.flashOn, isNotNull);
      expect(AppColors.flashOff, isNotNull);
      expect(AppColors.flashAuto, isNotNull);
    });

    test('should have background and surface colors defined', () {
      expect(AppColors.background, isNotNull);
      expect(AppColors.surface, isNotNull);
      expect(AppColors.surfaceVariant, isNotNull);
    });

    test('should have error and success colors defined', () {
      expect(AppColors.error, isNotNull);
      expect(AppColors.success, isNotNull);
    });
  });
}
