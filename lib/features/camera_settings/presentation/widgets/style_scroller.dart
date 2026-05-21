import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

class StyleScroller extends StatelessWidget {
  final CameraStyle? selected;
  final bool enabled;
  final ValueChanged<CameraStyle?> onSelected;

  const StyleScroller({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    // Synthetic leading "Original" chip + the enum-driven chips.
    final itemCount = CameraStyle.values.length + 1;

    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: itemCount,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            if (i == 0) {
              return _chip(
                label: 'Original',
                isSelected: selected == null,
                onTap: () => onSelected(null),
              );
            }
            final style = CameraStyle.values[i - 1];
            return _chip(
              label: style.displayName,
              isSelected: style == selected,
              onTap: () => onSelected(style),
            );
          },
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            label,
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
