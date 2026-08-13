import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/datasources/photo_manager_facade.dart';
import 'package:mocktail/mocktail.dart';

class MockPhotoManagerFacade extends Mock implements PhotoManagerFacade {}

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

  group('GalleryLocalDataSource.savePhoto', () {
    late MockPhotoManagerFacade photoManager;
    late GalleryLocalDataSource dataSource;

    setUp(() {
      photoManager = MockPhotoManagerFacade();
      dataSource = GalleryLocalDataSource(photoManager: photoManager);
      when(() => photoManager.hasAccess()).thenAnswer((_) async => true);
    });

    test('returns existing saved path without re-saving when filename '
        'already exists in MediaStore', () async {
      // arrange
      when(
        () => photoManager.findSavedPhotoPath('Klik_CAP1'),
      ).thenAnswer((_) async => '/dcim/Klik/Klik_CAP1.jpg');

      // act
      final result = await dataSource.savePhoto(
        '/tmp/styled.jpg',
        filename: 'Klik_CAP1',
      );

      // assert
      expect(result.getOrElse((_) => ''), '/dcim/Klik/Klik_CAP1.jpg');
      verifyNever(
        () => photoManager.saveImage(
          any(),
          title: any(named: 'title'),
          relativePath: any(named: 'relativePath'),
        ),
      );
    });

    test('saves normally when filename has no existing match', () async {
      // arrange
      when(
        () => photoManager.findSavedPhotoPath('Klik_CAP1'),
      ).thenAnswer((_) async => null);
      when(
        () => photoManager.saveImage(
          any(),
          title: any(named: 'title'),
          relativePath: any(named: 'relativePath'),
        ),
      ).thenAnswer((_) async => '/dcim/Klik/Klik_CAP1.jpg');

      // act
      final result = await dataSource.savePhoto(
        '/tmp/styled.jpg',
        filename: 'Klik_CAP1',
      );

      // assert
      expect(result.getOrElse((_) => ''), '/dcim/Klik/Klik_CAP1.jpg');
      verify(
        () => photoManager.saveImage(
          '/tmp/styled.jpg',
          title: 'Klik_CAP1',
          relativePath: any(named: 'relativePath'),
        ),
      ).called(1);
    });

    test('skips existence lookup when no filename is given', () async {
      // arrange
      when(
        () => photoManager.saveImage(
          any(),
          title: any(named: 'title'),
          relativePath: any(named: 'relativePath'),
        ),
      ).thenAnswer((_) async => '/dcim/Klik/Klik_x.jpg');

      // act
      final result = await dataSource.savePhoto('/tmp/styled.jpg');

      // assert
      expect(result.isRight(), true);
      verifyNever(() => photoManager.findSavedPhotoPath(any()));
    });

    test('returns StorageFailure when the insert fails', () async {
      // arrange
      when(
        () => photoManager.findSavedPhotoPath(any()),
      ).thenAnswer((_) async => null);
      when(
        () => photoManager.saveImage(
          any(),
          title: any(named: 'title'),
          relativePath: any(named: 'relativePath'),
        ),
      ).thenAnswer((_) async => null);

      // act
      final result = await dataSource.savePhoto(
        '/tmp/styled.jpg',
        filename: 'Klik_CAP1',
      );

      // assert
      expect(result.getLeft().toNullable(), isA<StorageFailure>());
    });

    test(
      'returns StorageFailure when the saved file path cannot be resolved',
      () async {
        // arrange
        when(
          () => photoManager.findSavedPhotoPath(any()),
        ).thenAnswer((_) async => null);
        when(
          () => photoManager.saveImage(
            any(),
            title: any(named: 'title'),
            relativePath: any(named: 'relativePath'),
          ),
        ).thenAnswer((_) async => '');

        // act
        final result = await dataSource.savePhoto(
          '/tmp/styled.jpg',
          filename: 'Klik_CAP1',
        );

        // assert
        expect(result.getLeft().toNullable(), isA<StorageFailure>());
      },
    );

    test(
      'returns PermissionFailure without saving when access is denied',
      () async {
        // arrange
        when(() => photoManager.hasAccess()).thenAnswer((_) async => false);

        // act
        final result = await dataSource.savePhoto('/tmp/styled.jpg');

        // assert
        expect(result.getLeft().toNullable(), isA<PermissionFailure>());
        verifyNever(
          () => photoManager.saveImage(
            any(),
            title: any(named: 'title'),
            relativePath: any(named: 'relativePath'),
          ),
        );
      },
    );
  });
}
