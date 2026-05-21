import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_bloc.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_event.dart';
import 'package:klik/features/camera_settings/presentation/bloc/camera_settings_state.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements CameraSettingsRepository {}

void main() {
  late MockRepo repo;

  setUpAll(() {
    registerFallbackValue(CaptureFormat.jpeg);
    registerFallbackValue(CameraStyle.s1_01);
  });

  setUp(() {
    repo = MockRepo();
    when(
      () => repo.loadFormat(),
    ).thenAnswer((_) async => right(CaptureFormat.jpeg));
    when(() => repo.loadStyle()).thenAnswer((_) async => right(null));
    when(() => repo.saveFormat(any())).thenAnswer((_) async => right(null));
    when(() => repo.saveStyle(any())).thenAnswer((_) async => right(null));
  });

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'LoadSettingsEvent hydrates from repository',
    build: () {
      when(
        () => repo.loadFormat(),
      ).thenAnswer((_) async => right(CaptureFormat.raw));
      when(
        () => repo.loadStyle(),
      ).thenAnswer((_) async => right(CameraStyle.s2_01));
      return CameraSettingsBloc(repository: repo);
    },
    act: (b) => b.add(const LoadSettingsEvent()),
    expect: () => [
      const CameraSettingsState(
        format: CaptureFormat.jpeg,
        style: CameraStyle.s2_01,
      ),
    ],
    verify: (_) => verify(() => repo.saveFormat(CaptureFormat.jpeg)).called(1),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectFormatEvent persists and updates state',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(style: CameraStyle.s1_01),
    act: (b) => b.add(const SelectFormatEvent(CaptureFormat.raw)),
    expect: () => [
      const CameraSettingsState(
        format: CaptureFormat.raw,
        style: CameraStyle.s1_01,
      ),
    ],
    verify: (_) => verify(() => repo.saveFormat(CaptureFormat.raw)).called(1),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectStyleEvent does nothing when format is RAW',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(format: CaptureFormat.raw),
    act: (b) => b.add(const SelectStyleEvent(CameraStyle.s1_01)),
    expect: () => <CameraSettingsState>[],
    verify: (_) => verifyNever(() => repo.saveStyle(any())),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectStyleEvent persists and updates state when format is JPEG',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(),
    act: (b) => b.add(const SelectStyleEvent(CameraStyle.s2_02)),
    expect: () => [const CameraSettingsState(style: CameraStyle.s2_02)],
    verify: (_) => verify(() => repo.saveStyle(CameraStyle.s2_02)).called(1),
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'ToggleMenuEvent flips isMenuOpen',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(),
    act: (b) => b.add(const ToggleMenuEvent()),
    expect: () => [const CameraSettingsState(isMenuOpen: true)],
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'CloseMenuEvent always closes',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(isMenuOpen: true),
    act: (b) => b.add(const CloseMenuEvent()),
    expect: () => [const CameraSettingsState()],
  );

  blocTest<CameraSettingsBloc, CameraSettingsState>(
    'SelectStyleEvent(null) clears style and persists null',
    build: () => CameraSettingsBloc(repository: repo),
    seed: () => const CameraSettingsState(style: CameraStyle.s2_02),
    act: (b) => b.add(const SelectStyleEvent(null)),
    expect: () => [const CameraSettingsState()],
    verify: (_) => verify(() => repo.saveStyle(null)).called(1),
  );
}
