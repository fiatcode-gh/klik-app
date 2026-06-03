import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:klik/core/widgets/top_status_text.dart';
import 'package:klik/features/camera/domain/usecases/apply_style_to_jpeg.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/capture_queue_state.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';
import 'package:klik/features/capture_queue/domain/entities/queued_capture.dart';
import 'package:klik/features/gallery/domain/usecases/save_photo.dart';
import 'package:path/path.dart' as p;

class CaptureQueue {
  static const int _softCap = 50;

  final ApplyStyleToJpeg _applyStyleToJpeg;
  final SavePhoto _savePhoto;
  final TopStatusController _topStatusController;
  final PendingCapturesStore _pendingCapturesStore;

  final ValueNotifier<CaptureQueueState> _state = ValueNotifier(
    const CaptureQueueState.empty(),
  );

  bool _draining = false;
  int _nextIdCounter = 0;

  CaptureQueue({
    required ApplyStyleToJpeg applyStyleToJpeg,
    required SavePhoto savePhoto,
    required TopStatusController topStatusController,
    required PendingCapturesStore pendingCapturesStore,
  }) : _applyStyleToJpeg = applyStyleToJpeg,
       _savePhoto = savePhoto,
       _topStatusController = topStatusController,
       _pendingCapturesStore = pendingCapturesStore;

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
    _persistInFlight();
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
      _persistInFlight();
      return;
    }

    final stem = p
        .basename(capture.rawJpegPath)
        .replaceAll(RegExp(r'\.[^.]+$'), '');
    final filename = 'Klik_$stem';
    final saveResult = await _savePhoto(styledPath, filename: filename);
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
      _persistInFlight();
      return;
    }

    _transition(
      capture.id,
      state: QueuedCaptureState.completed,
      styledJpegPath: styledPath,
      savedFilePath: filePath,
    );
    _persistInFlight();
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
    if (inFlight == 0) {
      _topStatusController.setSticky(null);
    } else if (inFlight == 1) {
      _topStatusController.setSticky('Developing…');
    } else {
      _topStatusController.setSticky('Developing $inFlight photos…');
    }
  }

  void _persistInFlight() {
    unawaited(_pendingCapturesStore.write(_serializeInFlight()));
  }

  List<PendingCaptureEntry> _serializeInFlight() {
    return _state.value.captures
        .where(
          (c) =>
              c.state == QueuedCaptureState.pending ||
              c.state == QueuedCaptureState.styling,
        )
        .map(
          (c) => PendingCaptureEntry(
            id: c.id,
            rawJpegPath: c.rawJpegPath,
            style: c.style,
          ),
        )
        .toList();
  }

  void dispose() {
    _state.dispose();
  }
}
