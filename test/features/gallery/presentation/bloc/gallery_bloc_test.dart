import 'package:bloc_test/bloc_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/usecases/delete_photos.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/get_photos.dart'
    as usecase;
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';
import 'package:mocktail/mocktail.dart';

class MockGetPhotos extends Mock implements usecase.GetPhotos {}

class MockDeletePhotos extends Mock implements usecase.DeletePhotos {}

void main() {
  late GalleryBloc bloc;
  late MockGetPhotos mockGetPhotos;
  late MockDeletePhotos mockDeletePhotos;

  final testPhotos = [
    Photo(
      id: 'photo1',
      path: '/path/to/photo1.jpg',
      dateTime: DateTime(2025, 4, 7),
      width: 1920,
      height: 1080,
      orientation: 1,
    ),
    Photo(
      id: 'photo2',
      path: '/path/to/photo2.jpg',
      dateTime: DateTime(2025, 4, 6),
      width: 1080,
      height: 1920,
      orientation: 6,
    ),
  ];

  setUp(() {
    mockGetPhotos = MockGetPhotos();
    mockDeletePhotos = MockDeletePhotos();
    bloc = GalleryBloc(
      getPhotos: mockGetPhotos,
      deletePhotos: mockDeletePhotos,
    );
  });

  tearDown(() {
    bloc.close();
  });

  group('GalleryBloc', () {
    blocTest<GalleryBloc, GalleryState>(
      'should emit [GalleryLoading, GalleryLoaded] when LoadPhotos succeeds',
      build: () {
        when(
          () => mockGetPhotos(),
        ).thenAnswer((_) async => Either.right(testPhotos));
        return bloc;
      },
      act: (bloc) => bloc.add(const LoadPhotos()),
      expect: () => [const GalleryLoading(), GalleryLoaded(photos: testPhotos)],
      verify: (_) {
        verify(() => mockGetPhotos()).called(1);
      },
    );

    blocTest<GalleryBloc, GalleryState>(
      'should emit [GalleryLoading, GalleryError] when LoadPhotos fails',
      build: () {
        when(() => mockGetPhotos()).thenAnswer(
          (_) async =>
              Either.left(StorageFailure(message: 'Failed to load photos')),
        );
        return bloc;
      },
      act: (bloc) => bloc.add(const LoadPhotos()),
      expect: () => [
        const GalleryLoading(),
        const GalleryError(message: 'Failed to load photos'),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should select photo when SelectPhoto is added',
      build: () {
        when(
          () => mockGetPhotos(),
        ).thenAnswer((_) async => Either.right(testPhotos));
        return bloc;
      },
      seed: () => GalleryLoaded(photos: testPhotos),
      act: (bloc) => bloc.add(SelectPhoto(testPhotos.first)),
      expect: () => [
        GalleryLoaded(
          photos: testPhotos,
          selectedPhotoIds: {testPhotos.first.id},
          isSelecting: true,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should deselect photo when DeselectPhoto is added',
      build: () => bloc,
      seed: () => GalleryLoaded(
        photos: testPhotos,
        selectedPhotoIds: {testPhotos.first.id},
        isSelecting: true,
      ),
      act: (bloc) => bloc.add(DeselectPhoto(testPhotos.first)),
      expect: () => [
        GalleryLoaded(
          photos: testPhotos,
          selectedPhotoIds: const {},
          isSelecting: false,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should toggle photo selection',
      build: () {
        when(
          () => mockGetPhotos(),
        ).thenAnswer((_) async => Either.right(testPhotos));
        return bloc;
      },
      seed: () => GalleryLoaded(photos: testPhotos),
      act: (bloc) => bloc.add(TogglePhotoSelection(testPhotos.first)),
      expect: () => [
        GalleryLoaded(
          photos: testPhotos,
          selectedPhotoIds: {testPhotos.first.id},
          isSelecting: true,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should toggle off a selected photo',
      build: () => bloc,
      seed: () => GalleryLoaded(
        photos: testPhotos,
        selectedPhotoIds: {testPhotos.first.id},
        isSelecting: true,
      ),
      act: (bloc) => bloc.add(TogglePhotoSelection(testPhotos.first)),
      expect: () => [
        GalleryLoaded(
          photos: testPhotos,
          selectedPhotoIds: const {},
          isSelecting: false,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should clear selection',
      build: () => bloc,
      seed: () => GalleryLoaded(
        photos: testPhotos,
        selectedPhotoIds: {testPhotos.first.id},
        isSelecting: true,
      ),
      act: (bloc) => bloc.add(const ClearSelection()),
      expect: () => [
        GalleryLoaded(
          photos: testPhotos,
          selectedPhotoIds: const {},
          isSelecting: false,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should delete selected photos and refresh',
      build: () {
        when(
          () => mockDeletePhotos(['photo1']),
        ).thenAnswer((_) async => Either.right(null));
        when(
          () => mockGetPhotos(),
        ).thenAnswer((_) async => Either.right([testPhotos.last]));
        return bloc;
      },
      seed: () => GalleryLoaded(
        photos: testPhotos,
        selectedPhotoIds: {'photo1'},
        isSelecting: true,
      ),
      act: (bloc) => bloc.add(const DeleteSelectedPhotos()),
      expect: () => [
        GalleryDeleting(
          photos: testPhotos,
          deletedCount: 1,
          selectedPhotoIds: {'photo1'},
          isSelecting: true,
        ),
        // Selection is cleared since deleted photos are removed from list
        GalleryLoaded(
          photos: [testPhotos.last],
          selectedPhotoIds: const {},
          isSelecting: false,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should emit PhotoViewing when ViewPhoto is added',
      build: () => bloc,
      seed: () => GalleryLoaded(photos: testPhotos),
      act: (bloc) => bloc.add(ViewPhoto(photo: testPhotos.first, index: 0)),
      expect: () => [
        PhotoViewing(
          photos: testPhotos,
          currentIndex: 0,
          selectedPhotoIds: const {},
          isSelecting: false,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should preserve selection when closing photo viewer',
      build: () => bloc,
      seed: () => GalleryLoaded(
        photos: testPhotos,
        selectedPhotoIds: {testPhotos.first.id, testPhotos.last.id},
        isSelecting: true,
      ),
      act: (bloc) => bloc
        ..add(ViewPhoto(photo: testPhotos.first, index: 0))
        ..add(const ClosePhotoViewer()),
      expect: () => [
        PhotoViewing(
          photos: testPhotos,
          currentIndex: 0,
          selectedPhotoIds: {testPhotos.first.id, testPhotos.last.id},
          isSelecting: true,
        ),
        GalleryLoaded(
          photos: testPhotos,
          selectedPhotoIds: {testPhotos.first.id, testPhotos.last.id},
          isSelecting: true,
        ),
      ],
    );

    blocTest<GalleryBloc, GalleryState>(
      'should not emit when ClosePhotoViewer added in non-PhotoViewing state',
      build: () => bloc,
      seed: () => GalleryLoaded(photos: testPhotos),
      act: (bloc) => bloc.add(const ClosePhotoViewer()),
      expect: () => [],
    );
  });
}
