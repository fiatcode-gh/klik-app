import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';
import 'package:klik/features/capture_queue/domain/entities/pending_capture_entry.dart';

class _MockPathProvider extends PathProviderPlatform {
  final String appSupportDir;
  _MockPathProvider(this.appSupportDir);
  @override
  Future<String?> getApplicationSupportPath() async => appSupportDir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory appSupportDir;
  late PendingCapturesStore store;

  setUp(() async {
    appSupportDir = await Directory.systemTemp.createTemp('pending_store_test');
    PathProviderPlatform.instance = _MockPathProvider(appSupportDir.path);
    store = PendingCapturesStore();
  });

  tearDown(() async {
    await appSupportDir.delete(recursive: true);
  });

  test('read on missing file returns empty list', () async {
    final result = await store.read();
    expect(result, isEmpty);
  });

  test(
    'read on corrupt JSON moves file aside and returns empty list',
    () async {
      final manifest = File('${appSupportDir.path}/pending_captures.json');
      await manifest.writeAsString('not valid json{{{');

      final result = await store.read();
      expect(result, isEmpty);

      final moved = appSupportDir
          .listSync()
          .where((e) => e.path.contains('pending_captures.json.corrupt-'))
          .toList();
      expect(moved, hasLength(1));
    },
  );

  test(
    'read on version mismatch moves file aside and returns empty list',
    () async {
      final manifest = File('${appSupportDir.path}/pending_captures.json');
      await manifest.writeAsString(jsonEncode({'version': 99, 'captures': []}));

      final result = await store.read();
      expect(result, isEmpty);
    },
  );

  test('read returns entries with non-existent rawJpegPath dropped', () async {
    final manifest = File('${appSupportDir.path}/pending_captures.json');
    final existingFile = File('${appSupportDir.path}/CAP1.jpg');
    await existingFile.writeAsBytes([0]);
    await manifest.writeAsString(
      jsonEncode({
        'version': 1,
        'captures': [
          {'id': 'a', 'rawJpegPath': existingFile.path, 'style': 's1_01'},
          {'id': 'b', 'rawJpegPath': '/nonexistent/CAP2.jpg', 'style': null},
        ],
      }),
    );

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single.id, 'a');
  });

  test('write then read round-trips a single entry', () async {
    final entry = PendingCaptureEntry(
      id: 'cap-7',
      rawJpegPath: '${appSupportDir.path}/CAP123.jpg',
      style: null,
    );
    await File(entry.rawJpegPath).writeAsBytes([0]);
    await store.write([entry]);

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single, equals(entry));
  });

  test('write then read preserves multiple entries in order', () async {
    final entries = [
      PendingCaptureEntry(
        id: 'cap-1',
        rawJpegPath: '${appSupportDir.path}/CAP1.jpg',
        style: null,
      ),
      PendingCaptureEntry(
        id: 'cap-2',
        rawJpegPath: '${appSupportDir.path}/CAP2.jpg',
        style: CameraStyle.s1_01,
      ),
      PendingCaptureEntry(
        id: 'cap-3',
        rawJpegPath: '${appSupportDir.path}/CAP3.jpg',
        style: null,
      ),
    ];
    for (final e in entries) {
      await File(e.rawJpegPath).writeAsBytes([0]);
    }
    await store.write(entries);

    final result = await store.read();
    expect(result, hasLength(3));
    expect(result[0].id, 'cap-1');
    expect(result[1].id, 'cap-2');
    expect(result[1].style, CameraStyle.s1_01);
    expect(result[2].id, 'cap-3');
  });

  test('serialized JSON has version 1 envelope', () async {
    await store.write([]);

    final manifest = File('${appSupportDir.path}/pending_captures.json');
    final raw = await manifest.readAsString();
    final envelope = jsonDecode(raw) as Map<String, dynamic>;
    expect(envelope['version'], 1);
    expect(envelope['captures'], isEmpty);
  });

  test(
    'concurrent writes are serialized; final content matches the last call',
    () async {
      final entryA = PendingCaptureEntry(
        id: 'cap-a',
        rawJpegPath: '${appSupportDir.path}/CAP_A.jpg',
        style: null,
      );
      final entryB = PendingCaptureEntry(
        id: 'cap-b',
        rawJpegPath: '${appSupportDir.path}/CAP_B.jpg',
        style: null,
      );
      await File(entryA.rawJpegPath).writeAsBytes([0]);
      await File(entryB.rawJpegPath).writeAsBytes([0]);

      final f1 = store.write([entryA]);
      final f2 = store.write([entryB]);
      await Future.wait([f1, f2]);

      final result = await store.read();
      expect(result, hasLength(1));
      expect(result.single.id, 'cap-b');
    },
  );

  test(
    'write overwrites a stale .tmp file from a previous crashed write',
    () async {
      final tmpPath = '${appSupportDir.path}/pending_captures.json.tmp';
      await File(tmpPath).writeAsString('stale partial content');

      final entry = PendingCaptureEntry(
        id: 'cap-1',
        rawJpegPath: '${appSupportDir.path}/CAP1.jpg',
        style: null,
      );
      await File(entry.rawJpegPath).writeAsBytes([0]);
      await store.write([entry]);

      final result = await store.read();
      expect(result, hasLength(1));
      expect(result.single.id, 'cap-1');
    },
  );
}
