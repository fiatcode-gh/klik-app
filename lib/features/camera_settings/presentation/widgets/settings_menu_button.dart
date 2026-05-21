import 'package:flutter/material.dart';

class SettingsMenuButton extends StatelessWidget {
  final VoidCallback onTap;

  const SettingsMenuButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Icon(Icons.tune, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
