import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';

class PendingCapturesStore {
  static const int _currentVersion = 1;
  static const String _fileName = 'pending_captures.json';

  Future<void>? _pendingWrite;

  Future<File> _resolveFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }

  Future<List<PendingCaptureEntry>> read() async {
    final file = await _resolveFile();
    if (!await file.exists()) return [];

    final Map<String, dynamic> envelope;
    try {
      final raw = await file.readAsString();
      envelope = jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      developer.log(
        'PendingCapturesStore: corrupt manifest, moving aside: $e',
        name: 'klik.capture_queue',
      );
      await _moveAside(file);
      return [];
    }

    if (envelope['version'] != _currentVersion) {
      developer.log(
        'PendingCapturesStore: version mismatch (${envelope['version']}), moving aside',
        name: 'klik.capture_queue',
      );
      await _moveAside(file);
      return [];
    }

    final List<dynamic> rawCaptures =
        (envelope['captures'] as List<dynamic>?) ?? const [];
    final entries = <PendingCaptureEntry>[];
    for (final raw in rawCaptures) {
      try {
        final map = raw as Map<String, dynamic>;
        final id = map['id'] as String;
        final rawJpegPath = map['rawJpegPath'] as String;
        final styleName = map['style'] as String?;
        final style = styleName == null ? null : _parseStyle(styleName);
        if (styleName != null && style == null) continue;

        if (!await File(rawJpegPath).exists()) {
          developer.log(
            'PendingCapturesStore: dropping $id, raw file gone: $rawJpegPath',
            name: 'klik.capture_queue',
          );
          continue;
        }

        entries.add(
          PendingCaptureEntry(id: id, rawJpegPath: rawJpegPath, style: style),
        );
      } catch (e) {
        developer.log(
          'PendingCapturesStore: skipping malformed entry: $e',
          name: 'klik.capture_queue',
        );
      }
    }
    return entries;
  }

  Future<void> write(List<PendingCaptureEntry> entries) async {
    final previous = _pendingWrite ?? Future<void>.value();
    final completer = Completer<void>();
    _pendingWrite = completer.future;
    try {
      await previous;
      final file = await _resolveFile();
      final envelope = {
        'version': _currentVersion,
        'captures': entries
            .map(
              (e) => {
                'id': e.id,
                'rawJpegPath': e.rawJpegPath,
                'style': e.style?.name,
              },
            )
            .toList(),
      };
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(envelope));
      await tmp.rename(file.path);
    } finally {
      completer.complete();
    }
  }

  CameraStyle? _parseStyle(String name) {
    for (final s in CameraStyle.values) {
      if (s.name == name) return s;
    }
    return null;
  }

  Future<void> _moveAside(File file) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final moved = File('${file.path}.corrupt-$ts');
    try {
      await file.rename(moved.path);
    } catch (_) {}
  }
}
