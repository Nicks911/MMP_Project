import 'package:flutter/material.dart';

import '../app/design_tokens.dart';

/// Soft-deleted block matching `design.md` Section 5:
/// Displays `<telah dihapus admin>` in italic gray within a neutral thin-bordered box
/// when a report or comment was soft-deleted by an Admin.
class SoftDeletedBlock extends StatelessWidget {
  const SoftDeletedBlock({super.key, this.isCompact = false});

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: isCompact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.delete_outline_rounded,
            size: isCompact ? 16 : 18,
            color: c.textMuted,
          ),
          const SizedBox(width: 8),
          Text(
            'Konten telah dihapus oleh admin',
            style: TextStyle(
              color: c.textMuted,
              fontSize: isCompact ? 12 : 13,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
