import 'package:flutter/material.dart';
import 'package:klik/app.dart';
import 'package:klik/core/di/injection_container.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  runApp(const KlikApp());
}
