import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/data/repositories/camera_settings_repository_impl.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:mocktail/mocktail.dart';

class MockDs extends Mock implements CameraSettingsLocalDataSource {}

void main() {
  late MockDs ds;
  late CameraSettingsRepositoryImpl repo;

  setUp(() {
    ds = MockDs();
    repo = CameraSettingsRepositoryImpl(localDataSource: ds);
  });

  test('loadFormat delegates to data source', () async {
    when(
      () => ds.readFormat(),
    ).thenAnswer((_) async => right(CaptureFormat.raw));
    expect(await repo.loadFormat(), right(CaptureFormat.raw));
  });

  test('saveFormat delegates to data source', () async {
    when(
      () => ds.writeFormat(CaptureFormat.raw),
    ).thenAnswer((_) async => right(null));
    final result = await repo.saveFormat(CaptureFormat.raw);
    expect(result, right(null));
    verify(() => ds.writeFormat(CaptureFormat.raw)).called(1);
  });

  test('loadStyle delegates to data source', () async {
    when(
      () => ds.readStyle(),
    ).thenAnswer((_) async => right(CameraStyle.s2_01));
    expect(await repo.loadStyle(), right(CameraStyle.s2_01));
  });

  test('saveStyle delegates to data source', () async {
    when(
      () => ds.writeStyle(CameraStyle.s1_02),
    ).thenAnswer((_) async => right(null));
    final result = await repo.saveStyle(CameraStyle.s1_02);
    expect(result, right(null));
    verify(() => ds.writeStyle(CameraStyle.s1_02)).called(1);
  });

  test('propagates StorageFailure from data source', () async {
    final failure = StorageFailure(message: 'disk full');
    when(() => ds.readFormat()).thenAnswer((_) async => left(failure));
    expect(await repo.loadFormat(), left(failure));
  });
}
