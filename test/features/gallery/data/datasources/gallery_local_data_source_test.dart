import 'package:flutter_test/flutter_test.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';

void main() {
  group('GalleryLocalDataSource.resolveFileName', () {
    test('returns provided filename as-is when not null', () {
      expect(
        GalleryLocalDataSource.resolveFileName(filename: 'Klik_CAP123.jpg'),
        'Klik_CAP123.jpg',
      );
    });

    test('returns timestamp-based name when filename is null', () {
      final ts = DateTime(2026, 1, 1, 12, 0, 0);
      final result = GalleryLocalDataSource.resolveFileName(now: ts);
      expect(result, startsWith('Klik_'));
      expect(result, endsWith('.jpg'));
      expect(result, contains('2026'));
    });

    test('null filename with null now uses system clock', () {
      final result = GalleryLocalDataSource.resolveFileName();
      expect(result, matches(RegExp(r'^Klik_.+\.jpg$')));
    });
  });
}
