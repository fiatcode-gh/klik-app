import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late CameraSettingsLocalDataSource ds;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ds = CameraSettingsLocalDataSource(prefs: prefs);
  });

  test('returns jpeg when no format stored', () async {
    final result = await ds.readFormat();
    expect(result, right(CaptureFormat.jpeg));
  });

  test('round-trips format', () async {
    await ds.writeFormat(CaptureFormat.raw);
    final result = await ds.readFormat();
    expect(result, right(CaptureFormat.raw));
  });

  test('returns null when no style stored', () async {
    final result = await ds.readStyle();
    expect(result, right(null));
  });

  test('round-trips style', () async {
    await ds.writeStyle(CameraStyle.s2_01);
    final result = await ds.readStyle();
    expect(result, right(CameraStyle.s2_01));
  });

  test('writing null style clears it', () async {
    await ds.writeStyle(CameraStyle.s1_01);
    await ds.writeStyle(null);
    final result = await ds.readStyle();
    expect(result, right(null));
  });
}
