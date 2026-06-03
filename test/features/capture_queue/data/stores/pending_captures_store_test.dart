import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:klik/features/capture_queue/data/stores/pending_captures_store.dart';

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

  test('read on corrupt JSON moves file aside and returns empty list',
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
  });

  test('read on version mismatch moves file aside and returns empty list',
      () async {
    final manifest = File('${appSupportDir.path}/pending_captures.json');
    await manifest.writeAsString(jsonEncode({'version': 99, 'captures': []}));

    final result = await store.read();
    expect(result, isEmpty);
  });

  test('read returns entries with non-existent rawJpegPath dropped', () async {
    final manifest = File('${appSupportDir.path}/pending_captures.json');
    final existingFile = File('${appSupportDir.path}/CAP1.jpg');
    await existingFile.writeAsBytes([0]);
    await manifest.writeAsString(jsonEncode({
      'version': 1,
      'captures': [
        {'id': 'a', 'rawJpegPath': existingFile.path, 'style': 's1_01'},
        {'id': 'b', 'rawJpegPath': '/nonexistent/CAP2.jpg', 'style': null},
      ],
    }));

    final result = await store.read();
    expect(result, hasLength(1));
    expect(result.single.id, 'a');
  });
}
