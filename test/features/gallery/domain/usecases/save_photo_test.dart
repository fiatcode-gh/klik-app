import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:mocktail/mocktail.dart';

class _MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late _MockGalleryRepository repo;
  late SavePhoto usecase;

  setUp(() {
    repo = _MockGalleryRepository();
    usecase = SavePhoto(repo);
  });

  test('forwards filename to repository.savePhoto when provided', () async {
    when(
      () => repo.savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/Klik_CAP123.jpg'));

    final result = await usecase('/src/path.jpg', filename: 'Klik_CAP123.jpg');

    expect(result.isRight(), isTrue);
    verify(
      () => repo.savePhoto('/src/path.jpg', filename: 'Klik_CAP123.jpg'),
    ).called(1);
  });

  test('omits filename when not provided (share/copy callers)', () async {
    when(
      () => repo.savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => right('/dcim/Klik/Klik_ts.jpg'));

    final result = await usecase('/src/path.jpg');

    expect(result.isRight(), isTrue);
    verify(() => repo.savePhoto('/src/path.jpg', filename: null)).called(1);
  });

  test('forwards repository failure', () async {
    when(
      () => repo.savePhoto(any(), filename: any(named: 'filename')),
    ).thenAnswer((_) async => left(StorageFailure(message: 'boom')));

    final result = await usecase('/src/path.jpg', filename: 'Klik_CAP1.jpg');

    expect(result.isLeft(), isTrue);
    result.fold(
      (f) => expect(f, isA<StorageFailure>()),
      (_) => fail('expected left'),
    );
  });
}
