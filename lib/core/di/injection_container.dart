import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:klik/core/services/permission_service.dart';
import 'package:klik/features/camera/data/datasources/camera_local_data_source.dart';
import 'package:klik/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';
import 'package:klik/features/camera/domain/usecases/capture_photo.dart';
import 'package:klik/features/camera/domain/usecases/dispose_camera.dart';
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart';
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart';
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/data/repositories/camera_settings_repository_impl.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_bloc.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/gallery_repository_impl.dart';
import 'package:klik/features/gallery/data/repositories/photo_repository_impl.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';
import 'package:klik/features/gallery/domain/usecases/copy_photo_to_clipboard.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:klik/features/gallery/domain/usecases/share_photo.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/services/capture_queue.dart';
import 'package:klik/core/widgets/top_status_text.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);

  // === Core Services ===
  sl.registerLazySingleton<PermissionService>(() => PermissionService());
  sl.registerLazySingleton<TopStatusController>(() => TopStatusController());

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
  sl.registerLazySingleton(() => ApplyStyleToJpeg());

  // BLoC
  sl.registerLazySingleton<CameraBloc>(
    () => CameraBloc(
      initializeCamera: sl<InitializeCamera>(),
      capturePhoto: sl<CapturePhoto>(),
      setFlashMode: sl<SetFlashMode>(),
      disposeCamera: sl<DisposeCamera>(),
      controllerProvider: sl<CameraControllerProvider>(),
      cameraRepository: sl<CameraRepository>(),
      captureQueue: sl<CaptureQueue>(),
      topStatusController: sl<TopStatusController>(),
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
  sl.registerLazySingleton<PhotoRepository>(() => sl<PhotoRepositoryImpl>());

  // Use cases
  sl.registerLazySingleton(() => SavePhoto(sl<GalleryRepository>()));
  sl.registerLazySingleton(() => SharePhoto(sl<PhotoRepository>()));
  sl.registerLazySingleton(() => CopyPhotoToClipboard(sl<PhotoRepository>()));

  // === Capture Queue ===
  sl.registerLazySingleton<PendingCapturesStore>(() => PendingCapturesStore());
  sl.registerLazySingleton<CaptureQueue>(
    () => CaptureQueue(
      applyStyleToJpeg: sl<ApplyStyleToJpeg>(),
      savePhoto: sl<SavePhoto>(),
      topStatusController: sl<TopStatusController>(),
      pendingCapturesStore: sl<PendingCapturesStore>(),
    ),
  );

  // === Camera Settings Feature ===
  sl.registerLazySingleton<CameraSettingsLocalDataSource>(
    () => CameraSettingsLocalDataSource(prefs: sl<SharedPreferences>()),
  );
  sl.registerLazySingleton<CameraSettingsRepository>(
    () => CameraSettingsRepositoryImpl(
      localDataSource: sl<CameraSettingsLocalDataSource>(),
    ),
  );
  sl.registerFactory<CameraSettingsBloc>(
    () => CameraSettingsBloc(repository: sl<CameraSettingsRepository>()),
  );
}
