import 'dart:io';

import 'package:flutter/material.dart';

import '../app/kotaku_app.dart';
import '../models/city_report.dart';

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.onVote,
  });

  final CityReport report;
  final VoidCallback onTap;
  final VoidCallback? onVote;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (report.isPinned)
              Container(
                width: double.infinity,
                color: const Color(0xFFFFF3D6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.push_pin_rounded,
                      size: 15,
                      color: Color(0xFF9A6700),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'DARURAT',
                      style: TextStyle(
                        color: Color(0xFF805500),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            if (report.photoPath != null)
              Image.file(
                File(report.photoPath!),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _PhotoPlaceholder(category: report.category, height: 150),
              )
            else
              _PhotoPlaceholder(category: report.category, height: 120),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          report.category,
                          style: const TextStyle(
                            color: teal,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _StatusChip(status: report.status),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    report.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 16,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    report.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: muted,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          report.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ),
                      Text(
                        _timeAgo(report.createdAt),
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      _MetaButton(
                        icon: report.isUpvoted
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.thumb_up_alt_outlined,
                        label: '${report.votes}',
                        selected: report.isUpvoted,
                        onTap: onVote,
                      ),
                      const SizedBox(width: 18),
                      _MetaButton(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: '${report.comments.length}',
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: muted,
                        size: 20,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({required this.category, required this.height});

  final String category;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = _categoryStyle(category);
    return Container(
      height: height,
      width: double.infinity,
      color: style.$1,
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -34,
            child: Icon(style.$2, size: 150, color: style.$3),
          ),
          Positioned(
            left: 16,
            bottom: 14,
            child: Row(
              children: [
                Icon(style.$2, size: 18, color: style.$4),
                const SizedBox(width: 7),
                Text(
                  'Kondisi ${category.toLowerCase()}',
                  style: TextStyle(
                    color: style.$4,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ReportStatus.reported => const Color(0xFF64748B),
      ReportStatus.inProgress => const Color(0xFFF59E0B),
      ReportStatus.done => const Color(0xFF16A34A),
      ReportStatus.cannotResolve => const Color(0xFFDC2626),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MetaButton extends StatelessWidget {
  const _MetaButton({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, size: 17, color: selected ? teal : muted),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: selected ? teal : muted,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

(Color, IconData, Color, Color) _categoryStyle(String category) {
  return switch (category) {
    'Sampah' => (
      const Color(0xFFF0F7E9),
      Icons.delete_sweep_rounded,
      const Color(0xFFDCEBCB),
      const Color(0xFF54773B),
    ),
    'Banjir & Drainase' => (
      const Color(0xFFEAF4FA),
      Icons.water_rounded,
      const Color(0xFFC9E4F1),
      const Color(0xFF28708B),
    ),
    'Lampu Jalan' => (
      const Color(0xFFFFF5E4),
      Icons.lightbulb_rounded,
      const Color(0xFFFFE6B5),
      const Color(0xFF9B6B13),
    ),
    'Fasilitas Umum' => (
      const Color(0xFFF0EDFA),
      Icons.accessible_forward_rounded,
      const Color(0xFFDDD6F1),
      const Color(0xFF655293),
    ),
    _ => (
      const Color(0xFFE8F4F2),
      Icons.construction_rounded,
      const Color(0xFFCDE6E1),
      const Color(0xFF32796D),
    ),
  };
}

String _timeAgo(DateTime date) {
  final difference = DateTime.now().difference(date);
  if (difference.inMinutes < 60) return '${difference.inMinutes} mnt lalu';
  if (difference.inHours < 24) return '${difference.inHours} jam lalu';
  return '${difference.inDays} hari lalu';
}
