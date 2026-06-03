import 'package:flutter/material.dart';
import 'package:klik/app.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/features/capture_queue/recover_pending_captures.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  await recoverPendingCaptures();
  runApp(const KlikApp());
}
