import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/features/camera/presentation/bloc/camera_bloc.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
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

  @override
  void initState() {
    super.initState();
    _cameraBloc = sl<CameraBloc>();
    _galleryBloc = sl<GalleryBloc>();
    _cameraBloc.add(const InitializeCameraEvent());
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
            child: CameraPage(cameraBloc: _cameraBloc),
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
