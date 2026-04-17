import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/theme/app_theme.dart';
import 'package:klik/core/theme/app_colors.dart';

void main() {
  setUpAll(() {
    WidgetsFlutterBinding.ensureInitialized();
  });

  group('AppTheme', () {
    test('should return dark theme', () {
      final ThemeData theme = AppTheme.dark;

      expect(theme, isNotNull);
      expect(theme.brightness, Brightness.dark);
    });

    test('should use Material3', () {
      final ThemeData theme = AppTheme.dark;

      expect(theme.useMaterial3, true);
    });

    test('should have primary color from AppColors', () {
      final ThemeData theme = AppTheme.dark;

      expect(theme.colorScheme.primary, AppColors.primary);
    });

    test('should have scaffold background color', () {
      final ThemeData theme = AppTheme.dark;

      expect(theme.scaffoldBackgroundColor, AppColors.background);
    });

    test('should have text theme defined', () {
      final ThemeData theme = AppTheme.dark;

      expect(theme.textTheme, isNotNull);
      expect(theme.textTheme.bodyLarge, isNotNull);
      expect(theme.textTheme.titleLarge, isNotNull);
    });
  });
}
