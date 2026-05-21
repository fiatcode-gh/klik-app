import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:klik/core/widgets/top_status_text.dart';
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/capture_queue_state.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';

class CaptureQueue {
  static const int _softCap = 50;

  final ApplyStyleToJpeg _applyStyleToJpeg;
  final SavePhoto _savePhoto;
  final TopStatusController _topStatusController;

  final ValueNotifier<CaptureQueueState> _state = ValueNotifier(
    const CaptureQueueState.empty(),
  );

  bool _draining = false;
  int _nextIdCounter = 0;
  // Sentinel that differs from any String? value so the first call always fires.
  static const Object _notSet = Object();
  Object? _lastStickyMessage = _notSet;

  CaptureQueue({
    required ApplyStyleToJpeg applyStyleToJpeg,
    required SavePhoto savePhoto,
    required TopStatusController topStatusController,
  }) : _applyStyleToJpeg = applyStyleToJpeg,
       _savePhoto = savePhoto,
       _topStatusController = topStatusController;

  ValueListenable<CaptureQueueState> get listenable => _state;

  /// Enqueue a capture for styling + saving. Returns null if the soft cap
  /// would be exceeded (queue full). Otherwise returns the assigned id.
  String? enqueue({required String rawJpegPath, required CameraStyle? style}) {
    final inFlight = _state.value.captures
        .where(
          (c) =>
              c.state == QueuedCaptureState.pending ||
              c.state == QueuedCaptureState.styling,
        )
        .length;
    if (inFlight >= _softCap) {
      developer.log(
        'CaptureQueue full ($inFlight in-flight >= $_softCap); dropping enqueue',
        name: 'klik.capture_queue',
      );
      return null;
    }

    final id = 'cap-${_nextIdCounter++}';
    final capture = QueuedCapture(
      id: id,
      rawJpegPath: rawJpegPath,
      style: style,
    );
    _state.value = CaptureQueueState(
      captures: [..._state.value.captures, capture],
    );
    _updateDevelopingStatus();
    unawaited(_drainLoop());
    return id;
  }

  Future<void> _drainLoop() async {
    if (_draining) return;
    _draining = true;
    try {
      while (true) {
        final next = _firstPending();
        if (next == null) return;
        await _process(next);
      }
    } finally {
      _draining = false;
    }
  }

  QueuedCapture? _firstPending() {
    for (final c in _state.value.captures) {
      if (c.state == QueuedCaptureState.pending) return c;
    }
    return null;
  }

  Future<void> _process(QueuedCapture capture) async {
    _transition(capture.id, state: QueuedCaptureState.styling);

    final styleResult = await _applyStyleToJpeg(
      jpegPath: capture.rawJpegPath,
      style: capture.style,
    );

    final styledPath = styleResult.fold((_) => null, (p) => p);
    if (styledPath == null) {
      developer.log(
        'CaptureQueue: style failed for ${capture.id}',
        name: 'klik.capture_queue',
      );
      _topStatusController.show("Couldn't apply style");
      _transition(capture.id, state: QueuedCaptureState.failed);
      return;
    }

    final saveResult = await _savePhoto(styledPath);
    final filePath = saveResult.fold((_) => null, (p) => p);
    if (filePath == null) {
      developer.log(
        'CaptureQueue: save failed for ${capture.id}',
        name: 'klik.capture_queue',
      );
      _topStatusController.show("Couldn't save photo");
      _transition(
        capture.id,
        state: QueuedCaptureState.failed,
        styledJpegPath: styledPath,
      );
      return;
    }

    _transition(
      capture.id,
      state: QueuedCaptureState.completed,
      styledJpegPath: styledPath,
      savedFilePath: filePath,
    );
  }

  void _transition(
    String id, {
    required QueuedCaptureState state,
    String? styledJpegPath,
    String? savedFilePath,
  }) {
    final updated = _state.value.captures.map((c) {
      if (c.id != id) return c;
      return c.copyWith(
        state: state,
        styledJpegPath: styledJpegPath,
        savedFilePath: savedFilePath,
      );
    }).toList();
    _state.value = CaptureQueueState(captures: updated);
    _updateDevelopingStatus();
  }

  void _updateDevelopingStatus() {
    final inFlight = _state.value.captures
        .where(
          (c) =>
              c.state == QueuedCaptureState.pending ||
              c.state == QueuedCaptureState.styling,
        )
        .length;
    final String? message;
    if (inFlight == 0) {
      message = null;
    } else if (inFlight == 1) {
      message = 'Developing…';
    } else {
      message = 'Developing $inFlight photos…';
    }
    if (_lastStickyMessage == message) return;
    _lastStickyMessage = message;
    _topStatusController.setSticky(message);
  }

  void dispose() {
    _state.dispose();
  }
}
