import 'package:flutter/material.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

class FormatToggle extends StatelessWidget {
  final CaptureFormat value;
  final ValueChanged<CaptureFormat> onChanged;
  final Set<CaptureFormat> disabledFormats;

  const FormatToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.disabledFormats = const {},
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final f in CaptureFormat.values) ...[
          Expanded(child: _option(f)),
          if (f != CaptureFormat.values.last) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _option(CaptureFormat f) {
    final isSelected = f == value;
    final isDisabled = disabledFormats.contains(f);
    return Opacity(
      opacity: isDisabled ? 0.4 : 1.0,
      child: Material(
        color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: isDisabled ? null : () => onChanged(f),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    f.name.toUpperCase(),
                    style: TextStyle(
                      color: isSelected ? Colors.black : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (isDisabled) ...[
                    const SizedBox(width: 6),
                    Text(
                      'soon',
                      style: TextStyle(
                        color: (isSelected ? Colors.black : Colors.white)
                            .withValues(alpha: 0.6),
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
