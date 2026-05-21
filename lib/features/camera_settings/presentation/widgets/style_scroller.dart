import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class StyleScroller extends StatelessWidget {
  final CameraStyle? selected;
  final bool enabled;
  final ValueChanged<CameraStyle> onSelected;

  const StyleScroller({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: CameraStyle.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final style = CameraStyle.values[i];
            final isSelected = style == selected;
            return _chip(style, isSelected);
          },
        ),
      ),
    );
  }

  Widget _chip(CameraStyle style, bool isSelected) {
    return Material(
      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? () => onSelected(style) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            style.displayName,
            style: TextStyle(
              color: isSelected ? Colors.black : Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
