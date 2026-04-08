import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/features/camera/data/datasources/camera_local_data_source.dart';
import 'package:klik/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:klik/features/camera/domain/usecases/capture_photo.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/dispose_camera.dart'
    as usecase;
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/gallery_repository_impl.dart';
import 'package:klik/features/gallery/domain/usecases/delete_photos.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/get_photos.dart'
    as usecase;
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/pages/gallery_page.dart';
import 'package:klik/features/camera/presentation/pages/camera_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  late final CameraBloc _cameraBloc;
  late final GalleryBloc _galleryBloc;
  late final CameraLocalDataSource _cameraDataSource;

  @override
  void initState() {
    super.initState();
    _initializeBlocs();
  }

  void _initializeBlocs() {
    _cameraDataSource = CameraLocalDataSource();
    final cameraRepository = CameraRepositoryImpl(
      localDataSource: _cameraDataSource,
    );
    _cameraBloc = CameraBloc(
      initializeCamera: usecase.InitializeCamera(cameraRepository),
      capturePhoto: usecase.CapturePhoto(cameraRepository),
      setFlashMode: usecase.SetFlashMode(cameraRepository),
      disposeCamera: usecase.DisposeCamera(cameraRepository),
    );
    _cameraBloc.add(const InitializeCameraEvent());

    final galleryDataSource = GalleryLocalDataSource();
    final galleryRepository = GalleryRepositoryImpl(
      localDataSource: galleryDataSource,
    );
    _galleryBloc = GalleryBloc(
      getPhotos: usecase.GetPhotos(galleryRepository),
      deletePhotos: usecase.DeletePhotos(galleryRepository),
    );
    _galleryBloc.add(const LoadPhotos());
  }

  @override
  void dispose() {
    _cameraBloc.add(const DisposeCameraEvent());
    _cameraBloc.close();
    _galleryBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          BlocProvider.value(
            value: _cameraBloc,
            child: CameraPage(
              cameraBloc: _cameraBloc,
              cameraDataSource: _cameraDataSource,
            ),
          ),
          BlocProvider.value(
            value: _galleryBloc,
            child: GalleryPage(galleryBloc: _galleryBloc),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
          if (index == 1) {
            _galleryBloc.add(const RefreshPhotos());
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.camera_alt), label: 'Camera'),
          NavigationDestination(
            icon: Icon(Icons.photo_library),
            label: 'Gallery',
          ),
        ],
      ),
    );
  }
}
