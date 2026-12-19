import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class NoteChip extends StatelessWidget {
  final double? note;
  final String label;

  const NoteChip({super.key, this.note, required this.label});

  @override
  Widget build(BuildContext context) {
    final color =
        note != null ? AppColors.noteColor(note!) : AppColors.textHint;
    final bg = color.withAlpha(26);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(77)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, color: color),
          ),
          Text(
            note != null ? note!.toStringAsFixed(1) : '--',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
