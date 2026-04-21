import 'package:get_it/get_it.dart';
import 'package:klik/core/services/permission_service.dart';
import 'package:klik/features/camera/data/datasources/camera_local_data_source.dart';
import 'package:klik/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/capture_photo.dart';
import 'package:klik/features/camera/domain/usecases/dispose_camera.dart';
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart';
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart';
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/gallery_repository_impl.dart';
import 'package:klik/features/gallery/data/repositories/photo_repository_impl.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:klik/features/gallery/domain/usecases/copy_photo_to_clipboard.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:klik/features/gallery/domain/usecases/share_photo.dart';

final sl = GetIt.instance;

void initDependencies() {
  // === Core Services ===
  sl.registerLazySingleton<PermissionService>(() => PermissionService());

  // === Camera Feature ===

  // Data sources
  sl.registerLazySingleton<CameraLocalDataSource>(
    () => CameraLocalDataSource(permissionService: sl<PermissionService>()),
  );

  // Expose same instance as CameraControllerProvider
  sl.registerLazySingleton<CameraControllerProvider>(
    () => sl<CameraLocalDataSource>(),
  );

  // Repositories
  sl.registerLazySingleton<CameraRepository>(
    () => CameraRepositoryImpl(localDataSource: sl<CameraLocalDataSource>()),
  );

  // Use cases
  sl.registerLazySingleton(() => InitializeCamera(sl<CameraRepository>()));
  sl.registerLazySingleton(() => CapturePhoto(sl<CameraRepository>()));
  sl.registerLazySingleton(() => SetFlashMode(sl<CameraRepository>()));
  sl.registerLazySingleton(() => DisposeCamera(sl<CameraRepository>()));

  // BLoC
  sl.registerLazySingleton<CameraBloc>(
    () => CameraBloc(
      initializeCamera: sl<InitializeCamera>(),
      capturePhoto: sl<CapturePhoto>(),
      setFlashMode: sl<SetFlashMode>(),
      disposeCamera: sl<DisposeCamera>(),
      controllerProvider: sl<CameraControllerProvider>(),
      savePhoto: sl<SavePhoto>(),
      cameraRepository: sl<CameraRepository>(),
    ),
  );

  // === Shared Photo Use Cases (used by Camera and other features) ===

  // Data sources
  sl.registerLazySingleton<GalleryLocalDataSource>(
    () => GalleryLocalDataSource(),
  );
  sl.registerLazySingleton<PhotoRepositoryImpl>(
    () => PhotoRepositoryImpl(localDataSource: sl<GalleryLocalDataSource>()),
  );

  // Repositories
  sl.registerLazySingleton<GalleryRepository>(
    () => GalleryRepositoryImpl(localDataSource: sl<GalleryLocalDataSource>()),
  );
  sl.registerLazySingleton<PhotoRepository>(
    () => sl<PhotoRepositoryImpl>(),
  );

  // Use cases
  sl.registerLazySingleton(() => SavePhoto(sl<GalleryRepository>()));
  sl.registerLazySingleton(() => SharePhoto(sl<PhotoRepository>()));
  sl.registerLazySingleton(() => CopyPhotoToClipboard(sl<PhotoRepository>()));
}
