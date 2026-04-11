import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/features/gallery/domain/usecases/get_photos.dart';
import 'package:klik/features/gallery/domain/usecases/delete_photos.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';

class GalleryBloc extends Bloc<GalleryEvent, GalleryState> {
  final GetPhotos getPhotos;
  final DeletePhotos deletePhotos;

  GalleryBloc({required this.getPhotos, required this.deletePhotos})
    : super(const GalleryInitial()) {
    on<LoadPhotos>(_onLoadPhotos);
    on<RefreshPhotos>(_onRefreshPhotos);
    on<SelectPhoto>(_onSelectPhoto);
    on<DeselectPhoto>(_onDeselectPhoto);
    on<TogglePhotoSelection>(_onTogglePhotoSelection);
    on<ClearSelection>(_onClearSelection);
    on<DeleteSelectedPhotos>(_onDeleteSelectedPhotos);
    on<ViewPhoto>(_onViewPhoto);
    on<ClosePhotoViewer>(_onClosePhotoViewer);
  }

  Future<void> _onLoadPhotos(
    LoadPhotos event,
    Emitter<GalleryState> emit,
  ) async {
    emit(const GalleryLoading());

    final result = await getPhotos();

    result.fold(
      (failure) => emit(
        GalleryError(message: failure.message ?? 'Failed to load photos'),
      ),
      (photos) => emit(GalleryLoaded(photos: photos)),
    );
  }

  Future<void> _onRefreshPhotos(
    RefreshPhotos event,
    Emitter<GalleryState> emit,
  ) async {
    final currentState = state;
    final previousSelectedIds = currentState is GalleryLoaded
        ? currentState.selectedPhotoIds
        : <String>{};
    final wasSelecting =
        currentState is GalleryLoaded && currentState.isSelecting;

    final result = await getPhotos();

    result.fold(
      (failure) => emit(
        GalleryError(message: failure.message ?? 'Failed to refresh photos'),
      ),
      (photos) => emit(
        GalleryLoaded(
          photos: photos,
          selectedPhotoIds: previousSelectedIds,
          isSelecting: wasSelecting,
        ),
      ),
    );
  }

  void _onSelectPhoto(SelectPhoto event, Emitter<GalleryState> emit) {
    final currentState = state;
    if (currentState is! GalleryLoaded) return;

    final newSelectedIds = Set<String>.from(currentState.selectedPhotoIds);
    newSelectedIds.add(event.photo.id);

    emit(
      currentState.copyWith(
        selectedPhotoIds: newSelectedIds,
        isSelecting: true,
      ),
    );
  }

  void _onDeselectPhoto(DeselectPhoto event, Emitter<GalleryState> emit) {
    final currentState = state;
    if (currentState is! GalleryLoaded) return;

    final newSelectedIds = Set<String>.from(currentState.selectedPhotoIds);
    newSelectedIds.remove(event.photo.id);

    emit(
      currentState.copyWith(
        selectedPhotoIds: newSelectedIds,
        isSelecting: newSelectedIds.isNotEmpty,
      ),
    );
  }

  void _onTogglePhotoSelection(
    TogglePhotoSelection event,
    Emitter<GalleryState> emit,
  ) {
    final currentState = state;
    if (currentState is! GalleryLoaded) return;

    final newSelectedIds = Set<String>.from(currentState.selectedPhotoIds);
    if (currentState.isSelected(event.photo)) {
      newSelectedIds.remove(event.photo.id);
    } else {
      newSelectedIds.add(event.photo.id);
    }

    emit(
      currentState.copyWith(
        selectedPhotoIds: newSelectedIds,
        isSelecting: newSelectedIds.isNotEmpty,
      ),
    );
  }

  void _onClearSelection(ClearSelection event, Emitter<GalleryState> emit) {
    final currentState = state;
    if (currentState is! GalleryLoaded) return;

    emit(currentState.copyWith(selectedPhotoIds: const {}, isSelecting: false));
  }

  Future<void> _onDeleteSelectedPhotos(
    DeleteSelectedPhotos event,
    Emitter<GalleryState> emit,
  ) async {
    final currentState = state;
    if (currentState is! GalleryLoaded) return;

    final selectedIds = currentState.selectedPhotoIds.toList();
    if (selectedIds.isEmpty) return;

    final deletedCount = selectedIds.length;
    emit(
      GalleryDeleting(photos: currentState.photos, deletedCount: deletedCount),
    );

    final result = await deletePhotos(selectedIds);

    result.fold(
      (failure) {
        emit(
          GalleryError(message: failure.message ?? 'Failed to delete photos'),
        );
      },
      (_) {
        add(const RefreshPhotos());
      },
    );
  }

  void _onViewPhoto(ViewPhoto event, Emitter<GalleryState> emit) {
    final currentState = state;
    if (currentState is! GalleryLoaded) return;

    emit(PhotoViewing(photos: currentState.photos, currentIndex: event.index));
  }

  void _onClosePhotoViewer(ClosePhotoViewer event, Emitter<GalleryState> emit) {
    final currentState = state;
    if (currentState is! PhotoViewing) return;

    emit(
      GalleryLoaded(
        photos: currentState.photos,
        selectedPhotoIds: const {},
        isSelecting: false,
      ),
    );
  }
}
