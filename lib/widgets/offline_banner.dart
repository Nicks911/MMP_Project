import 'package:flutter/material.dart';

import '../app/design_tokens.dart';

/// Offline banner matching `design.md` Section 5:
/// Thin 32 dp bar displayed right below the AppBar when offline:
/// soft yellow background (`#FEF3C7`), text `#92400E`
/// "Mode offline — X laporan menunggu sinkron" + "Sinkronkan" action button.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    required this.pendingSyncCount,
    required this.onSync,
  });

  final int pendingSyncCount;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Container(
      height: 36,
      color: c.warningBg,
      padding: const EdgeInsets.symmetric(horizontal: KotaKuLayout.screenPaddingX),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            size: 16,
            color: c.warningFg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              pendingSyncCount > 0
                  ? 'Mode offline — $pendingSyncCount laporan menunggu sinkron'
                  : 'Mode offline — data tersimpan lokal',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.warningFg,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          InkWell(
            onTap: onSync,
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                'Sinkronkan',
                style: TextStyle(
                  color: c.warningFg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
