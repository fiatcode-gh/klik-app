import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:image/image.dart' as img;
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _MockPathProvider extends PathProviderPlatform {
  final String tempDir;
  _MockPathProvider(this.tempDir);
  @override
  Future<String?> getTemporaryPath() async => tempDir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late ApplyStyleToJpeg usecase;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('apply_style_test');
    PathProviderPlatform.instance = _MockPathProvider(tempDir.path);
    usecase = ApplyStyleToJpeg();
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('returns same path when style is null', () async {
    final src = File('${tempDir.path}/in.jpg');
    final image = img.Image(width: 4, height: 4);
    img.fill(image, color: img.ColorRgb8(128, 128, 128));
    await src.writeAsBytes(img.encodeJpg(image));

    final result = await usecase(jpegPath: src.path, style: null);

    expect(result, right(src.path));
  });

  // The GPU shader pipeline cannot be exercised in unit tests without an
  // Impeller-equipped binding. Shader correctness is validated via live preview
  // on device. The B&W grayscale test that relied on the removed CPU helper
  // has been removed accordingly.
}
