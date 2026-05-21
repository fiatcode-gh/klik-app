import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_shaders/flutter_shaders.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class FilmEmulationPreview extends StatefulWidget {
  final CameraStyle? style;
  final Widget child;

  const FilmEmulationPreview({
    super.key,
    required this.style,
    required this.child,
  });

  @override
  State<FilmEmulationPreview> createState() => _FilmEmulationPreviewState();
}

class _FilmEmulationPreviewState extends State<FilmEmulationPreview> {
  ui.FragmentProgram? _program;
  ui.Image? _lutImage;
  int _lutRequestId = 0;

  @override
  void initState() {
    super.initState();
    _loadProgram();
    _loadLutFor(widget.style);
  }

  @override
  void didUpdateWidget(covariant FilmEmulationPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) {
      _loadLutFor(widget.style);
    }
  }

  @override
  void dispose() {
    _lutImage?.dispose();
    _lutImage = null;
    super.dispose();
  }

  Future<void> _loadProgram() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'assets/shaders/film_emulation.frag',
      );
      if (!mounted) return;
      setState(() => _program = program);
    } catch (e, st) {
      debugPrint(
        'FilmEmulationPreview: failed to load shader program: $e\n$st',
      );
    }
  }

  Future<void> _loadLutFor(CameraStyle? style) async {
    final requestId = ++_lutRequestId;

    if (style == null) {
      if (!mounted) return;
      setState(() {
        _lutImage?.dispose();
        _lutImage = null;
      });
      return;
    }

    try {
      final bytes = await rootBundle.load(style.lutAssetPath);
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final frame = await codec.getNextFrame();

      // Discard if a newer request superseded this one or the widget unmounted.
      if (!mounted || requestId != _lutRequestId) {
        frame.image.dispose();
        return;
      }

      setState(() {
        _lutImage?.dispose();
        _lutImage = frame.image;
      });
    } catch (e, st) {
      debugPrint(
        'FilmEmulationPreview: failed to load LUT for $style: $e\n$st',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _program != null && _lutImage != null;
    if (widget.style == null || !ready) {
      return widget.child;
    }

    return AnimatedSampler((image, size, canvas) {
      final shader = _program!.fragmentShader();
      shader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setImageSampler(0, image)
        ..setImageSampler(1, _lutImage!);
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
    }, child: widget.child);
  }
}
