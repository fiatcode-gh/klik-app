import 'dart:io';

import 'package:camera/camera.dart';
import 'package:dartz/dartz.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/core/services/permission_service.dart';
import 'package:klik/core/utils/file_utils.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart' as domain;
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';

class CameraLocalDataSource implements CameraControllerProvider {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isFlashSupported = false;
  final PermissionService _permissionService;

  CameraLocalDataSource({PermissionService? permissionService})
    : _permissionService = permissionService ?? PermissionService();

  CameraController? get controller => _controller;

  FlashMode _mapFlashMode(domain.FlashMode mode) {
    switch (mode) {
      case domain.FlashMode.off:
        return FlashMode.off;
      case domain.FlashMode.on:
        return FlashMode.always;
      case domain.FlashMode.auto:
        return FlashMode.auto;
    }
  }

  domain.FlashMode _mapToDomainFlashMode(FlashMode mode) {
    switch (mode) {
      case FlashMode.off:
        return domain.FlashMode.off;
      case FlashMode.always:
      case FlashMode.torch:
        return domain.FlashMode.on;
      case FlashMode.auto:
        return domain.FlashMode.auto;
    }
  }

  Future<Either<Failure, void>> initialize() async {
    try {
      // Dispose any existing controller first
      await _controller?.dispose();
      _controller = null;

      final hasCameraPermission = await _permissionService
          .requestCameraPermission();
      if (!hasCameraPermission) {
        return const Left(
          PermissionFailure(message: 'Camera permission denied'),
        );
      }

      _cameras = await availableCameras();

      if (_cameras.isEmpty) {
        return const Left(CameraFailure(message: 'No cameras available'));
      }

      final backCamera = _cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      _controller = CameraController(
        backCamera,
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _controller!.initialize();

      // Probe flash support once during init and cache the result
      _isFlashSupported = await _checkFlashSupport();

      try {
        await _controller!.setFlashMode(FlashMode.off);
      } catch (_) {
        // Flash might not be supported, ignore
      }

      return const Right(null);
    } on CameraException catch (e) {
      return Left(
        CameraFailure(message: e.description ?? 'Camera initialization failed'),
      );
    } catch (e) {
      return Left(CameraFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> dispose() async {
    try {
      await _controller?.dispose();
      _controller = null;
      _isFlashSupported = false;
      return const Right(null);
    } catch (e) {
      return Left(CameraFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> setFlashMode(domain.FlashMode mode) async {
    try {
      if (_controller == null || !_controller!.value.isInitialized) {
        return const Left(CameraFailure(message: 'Camera not initialized'));
      }

      await _controller!.setFlashMode(_mapFlashMode(mode));
      return const Right(null);
    } on CameraException catch (e) {
      return Left(
        CameraFailure(message: e.description ?? 'Failed to set flash mode'),
      );
    }
  }

  Future<Either<Failure, domain.FlashMode>> getFlashMode() async {
    try {
      if (_controller == null || !_controller!.value.isInitialized) {
        return const Left(CameraFailure(message: 'Camera not initialized'));
      }

      final mode = _controller!.value.flashMode;
      return Right(_mapToDomainFlashMode(mode));
    } on CameraException catch (e) {
      return Left(
        CameraFailure(message: e.description ?? 'Failed to get flash mode'),
      );
    }
  }

  Future<Either<Failure, String>> capturePhoto() async {
    try {
      if (_controller == null || !_controller!.value.isInitialized) {
        return const Left(CameraFailure(message: 'Camera not initialized'));
      }

      final XFile image = await _controller!.takePicture();

      final String savedPath = await FileUtils.generatePhotoPath();

      await File(image.path).copy(savedPath);

      if (await File(image.path).exists()) {
        await File(image.path).delete();
      }

      return Right(savedPath);
    } on CameraException catch (e) {
      return Left(
        CameraFailure(message: e.description ?? 'Failed to capture photo'),
      );
    } catch (e) {
      return Left(CameraFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, bool>> isFlashSupported() async {
    return Right(_isFlashSupported);
  }

  Future<bool> _checkFlashSupport() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return false;
    }
    try {
      await _controller!.setFlashMode(FlashMode.always);
      final supported = _controller!.value.flashMode == FlashMode.always;
      await _controller!.setFlashMode(FlashMode.off);
      return supported;
    } catch (e) {
      return false;
    }
  }
}
