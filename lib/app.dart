import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_theme.dart';
import 'package:klik/features/home/presentation/pages/home_page.dart';

class KlikApp extends StatelessWidget {
  const KlikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Klik',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const HomePage(),
    );
  }
}
