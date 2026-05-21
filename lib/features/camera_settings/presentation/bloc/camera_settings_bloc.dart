import 'dart:developer' as developer;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_event.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';

class CameraSettingsBloc
    extends Bloc<CameraSettingsEvent, CameraSettingsState> {
  final CameraSettingsRepository repository;

  CameraSettingsBloc({required this.repository})
    : super(const CameraSettingsState()) {
    on<LoadSettingsEvent>(_onLoad);
    on<SelectFormatEvent>(_onSelectFormat);
    on<SelectStyleEvent>(_onSelectStyle);
    on<ToggleMenuEvent>(_onToggleMenu);
    on<CloseMenuEvent>(_onCloseMenu);
  }

  Future<void> _onLoad(
    LoadSettingsEvent event,
    Emitter<CameraSettingsState> emit,
  ) async {
    final fmtResult = await repository.loadFormat();
    final styleResult = await repository.loadStyle();

    fmtResult.fold(
      (failure) => developer.log(
        'CameraSettingsBloc: loadFormat failed',
        name: 'klik.camera_settings',
        error: failure.message,
      ),
      (_) {},
    );
    styleResult.fold(
      (failure) => developer.log(
        'CameraSettingsBloc: loadStyle failed',
        name: 'klik.camera_settings',
        error: failure.message,
      ),
      (_) {},
    );

    var format = fmtResult.getOrElse((_) => state.format);
    // RAW capture isn't implemented yet — coerce any stale preference back
    // to JPEG so the user isn't silently stuck in the snackbar fallback path.
    if (format == CaptureFormat.raw) {
      format = CaptureFormat.jpeg;
      await repository.saveFormat(format);
    }

    emit(
      state.copyWith(
        format: format,
        style: styleResult.getOrElse((_) => state.style),
      ),
    );
  }

  Future<void> _onSelectFormat(
    SelectFormatEvent event,
    Emitter<CameraSettingsState> emit,
  ) async {
    final result = await repository.saveFormat(event.format);
    result.fold(
      (failure) => developer.log(
        'CameraSettingsBloc: saveFormat failed',
        name: 'klik.camera_settings',
        error: failure.message,
      ),
      (_) {},
    );
    emit(state.copyWith(format: event.format));
  }

  Future<void> _onSelectStyle(
    SelectStyleEvent event,
    Emitter<CameraSettingsState> emit,
  ) async {
    if (!state.format.supportsStyleApplication) return;
    final result = await repository.saveStyle(event.style);
    result.fold(
      (failure) => developer.log(
        'CameraSettingsBloc: saveStyle failed',
        name: 'klik.camera_settings',
        error: failure.message,
      ),
      (_) {},
    );
    emit(
      event.style == null
          ? state.copyWith(clearStyle: true)
          : state.copyWith(style: event.style),
    );
  }

  void _onToggleMenu(ToggleMenuEvent event, Emitter<CameraSettingsState> emit) {
    emit(state.copyWith(isMenuOpen: !state.isMenuOpen));
  }

  void _onCloseMenu(CloseMenuEvent event, Emitter<CameraSettingsState> emit) {
    emit(state.copyWith(isMenuOpen: false));
  }
}
