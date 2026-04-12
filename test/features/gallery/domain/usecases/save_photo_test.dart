import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:mocktail/mocktail.dart';

class MockGalleryRepository extends Mock implements GalleryRepository {}

void main() {
  late SavePhoto savePhoto;
  late MockGalleryRepository mockRepository;

  setUp(() {
    mockRepository = MockGalleryRepository();
    savePhoto = SavePhoto(mockRepository);
  });

  test('should save photo through repository', () async {
    when(
      () => mockRepository.savePhoto('/tmp/photo.jpg'),
    ).thenAnswer((_) async => Either.right('/saved/photo.jpg'));

    final result = await savePhoto('/tmp/photo.jpg');

    expect(result, Either.right('/saved/photo.jpg'));
    verify(() => mockRepository.savePhoto('/tmp/photo.jpg')).called(1);
  });

  test('should return failure when save fails', () async {
    when(() => mockRepository.savePhoto('/tmp/photo.jpg')).thenAnswer(
      (_) async => Either.left(StorageFailure(message: 'Save failed')),
    );

    final result = await savePhoto('/tmp/photo.jpg');

    expect(result, Either.left(StorageFailure(message: 'Save failed')));
  });
}
