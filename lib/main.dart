import 'package:flutter/material.dart';
import 'package:klik/app.dart';
import 'package:klik/core/di/injection_container.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initDependencies();
  runApp(const KlikApp());
}
