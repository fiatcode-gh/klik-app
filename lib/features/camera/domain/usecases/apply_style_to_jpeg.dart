import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:fpdart/fpdart.dart';
import 'package:image/image.dart' as img;
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ApplyStyleToJpeg {
  static const _shaderAsset = 'assets/shaders/film_emulation.frag';

  ui.FragmentProgram? _program;
  final Map<CameraStyle, ui.Image> _lutCache = {};

  Future<Either<Failure, String>> call({
    required String jpegPath,
    required CameraStyle? style,
  }) async {
    if (style == null) return right(jpegPath);

    try {
      // Load shader program once and cache it.
      _program ??= await ui.FragmentProgram.fromAsset(_shaderAsset);

      // Read JPEG file from disk.
      final readSw = Stopwatch()..start();
      final srcBytes = await File(jpegPath).readAsBytes();
      readSw.stop();
      developer.log(
        'stage=readBytes ms=${readSw.elapsedMilliseconds}',
        name: 'klik.capture_timing',
      );

      // Decode the JPEG bytes into a ui.Image.
      final decodeSw = Stopwatch()..start();
      final srcImage = await _decodeImage(srcBytes);
      decodeSw.stop();
      developer.log(
        'stage=decodeJpeg ms=${decodeSw.elapsedMilliseconds} '
        'width=${srcImage.width} height=${srcImage.height}',
        name: 'klik.capture_timing',
      );
      try {
        // LUT is cached after first decode per style (avoids ~100-200ms
        // re-decode per capture).
        final lutCacheHit = _lutCache.containsKey(style);
        final lutSw = Stopwatch()..start();
        final lutImage = await _loadLut(style);
        lutSw.stop();
        developer.log(
          'stage=loadLut ms=${lutSw.elapsedMilliseconds} '
          'cache=${lutCacheHit ? "hit" : "miss"}',
          name: 'klik.capture_timing',
        );
        // Render the source through the shader to a new ui.Image.
        final renderSw = Stopwatch()..start();
        final styled = await _renderThroughShader(
          program: _program!,
          source: srcImage,
          lut: lutImage,
        );
        renderSw.stop();
        developer.log(
          'stage=renderShader ms=${renderSw.elapsedMilliseconds}',
          name: 'klik.capture_timing',
        );
        try {
          // Encode the styled image to JPEG and write to disk.
          // Use rawRgba to skip the PNG round-trip (saves 1.2-3.5s on 12MP).
          final readbackSw = Stopwatch()..start();
          final rawData = await styled.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          readbackSw.stop();
          developer.log(
            'stage=toByteData ms=${readbackSw.elapsedMilliseconds}',
            name: 'klik.capture_timing',
          );
          if (rawData == null) {
            return left(CameraFailure(message: 'Failed to read styled pixels'));
          }
          final width = styled.width;
          final height = styled.height;
          final rgbaBytes = rawData.buffer.asUint8List();

          // Build a transferable view — zero-copy move across the isolate
          // boundary (avoids the ~48 MB deep-copy and ~50-100 ms overhead).
          // Stopwatch covers the full round-trip: transferable construction,
          // isolate send, worker encode, and result return.
          final encodeSw = Stopwatch()..start();
          final transferable = TransferableTypedData.fromList([rgbaBytes]);

          // Hand the per-pixel encode off the UI isolate.
          final jpegBytes = await Isolate.run(
            () => _encodeJpegFromRgba(transferable, width, height),
          );
          encodeSw.stop();
          developer.log(
            'stage=encodeJpeg ms=${encodeSw.elapsedMilliseconds}',
            name: 'klik.capture_timing',
          );

          final writeSw = Stopwatch()..start();
          final tempDir = await getTemporaryDirectory();
          final outPath = p.join(
            tempDir.path,
            '${p.basenameWithoutExtension(jpegPath)}_styled.jpg',
          );
          await File(outPath).writeAsBytes(jpegBytes);
          writeSw.stop();
          developer.log(
            'stage=writeBytes ms=${writeSw.elapsedMilliseconds}',
            name: 'klik.capture_timing',
          );
          return right(outPath);
        } finally {
          styled.dispose();
        }
      } finally {
        srcImage.dispose();
      }
    } catch (e, st) {
      developer.log(
        'ApplyStyleToJpeg failed',
        name: 'klik.apply_style_to_jpeg',
        error: e,
        stackTrace: st,
      );
      return left(CameraFailure(message: 'Failed to apply style: $e'));
    }
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<ui.Image> _loadLut(CameraStyle style) async {
    final cached = _lutCache[style];
    if (cached != null) return cached;
    final bytes = await rootBundle.load(style.lutAssetPath);
    final image = await _decodeImage(bytes.buffer.asUint8List());
    _lutCache[style] = image;
    return image;
  }

  Future<ui.Image> _renderThroughShader({
    required ui.FragmentProgram program,
    required ui.Image source,
    required ui.Image lut,
  }) async {
    final shader = program.fragmentShader();
    shader
      ..setFloat(0, source.width.toDouble())
      ..setFloat(1, source.height.toDouble())
      ..setImageSampler(0, source)
      ..setImageSampler(1, lut);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      ui.Paint()..shader = shader,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(source.width, source.height);
    } finally {
      picture.dispose();
    }
  }
}

// Top-level so it can be sent to Isolate.run. Accepts a TransferableTypedData
// handle (zero-copy from the UI isolate) and encodes JPEG at quality 88
// (visually identical to 92 for camera output, ~30% faster encode).
Uint8List _encodeJpegFromRgba(
  TransferableTypedData rgbaHandle,
  int width,
  int height,
) {
  final rgba = rgbaHandle.materialize().asUint8List();
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return img.encodeJpg(image, quality: 88);
}
