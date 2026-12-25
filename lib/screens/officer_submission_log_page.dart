import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import '../widgets/platform_image.dart';
import '../widgets/report_status_style.dart';

/// Dedicated log screen shown immediately after Petugas submits evidence and
/// handling notes to Operator.
class OfficerSubmissionLogPage extends StatelessWidget {
  const OfficerSubmissionLogPage({
    super.key,
    required this.report,
    required this.assignment,
  });

  final CityReport report;
  final OfficerAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Log Pengiriman'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final horizontalPad = isWide ? 24.0 : 16.0;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                16,
                horizontalPad,
                24,
              ),
              child: Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusCard,
                          ),
                          border: Border.all(
                            color: c.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: c.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Bukti & Laporan Berhasil Dikirim ke Operator',
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Data di bawah ini tercatat sebagai log pengiriman '
                                    'resmi untuk diverifikasi Operator. Status publik '
                                    'laporan hanya diperbarui oleh Operator.',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      OfficerSubmissionLogCard(
                        report: report,
                        assignment: assignment,
                      ),
                      const SizedBox(height: 16),
                      if (constraints.maxWidth >= 600)
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            key: const ValueKey('officer-log-done-button'),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                            ),
                            label: const Text('Kembali ke Detail Tugas'),
                          ),
                        )
                      else
                        FilledButton.icon(
                          key: const ValueKey('officer-log-done-button'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Kembali ke Detail Tugas'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Reusable log card showing complete submitted report details:
/// Nama Laporan, Jalan Laporan, Nama Petugas, Tanggal & Waktu pengiriman,
/// Hasil & Catatan Penanganan, and Bukti Penanganan.
class OfficerSubmissionLogCard extends StatelessWidget {
  const OfficerSubmissionLogCard({
    super.key,
    required this.report,
    required this.assignment,
  });

  final CityReport report;
  final OfficerAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final submittedAt = assignment.submittedAt;
    final fieldRows = <Widget>[
      _LogFieldRow(
        icon: Icons.assignment_outlined,
        label: 'Nama Laporan',
        value: report.title,
      ),
      _LogFieldRow(
        icon: Icons.location_on_outlined,
        label: 'Jalan Laporan',
        value: report.address,
      ),
      _LogFieldRow(
        icon: Icons.badge_outlined,
        label: 'Nama Petugas',
        value: assignment.officerName,
      ),
      _LogFieldRow(
        icon: Icons.schedule_rounded,
        label: 'Tanggal & Waktu Pengiriman',
        value: submittedAt != null ? formatLogDateTime(submittedAt) : '-',
      ),
      if (assignment.outcome != null)
        _LogFieldRow(
          icon: Icons.fact_check_outlined,
          label: 'Hasil Penanganan',
          value: assignment.outcome!.label,
        ),
      _LogFieldRow(
        icon: Icons.notes_rounded,
        label: 'Catatan Penanganan',
        value: assignment.officerNote.isEmpty
            ? 'Tidak ada catatan.'
            : assignment.officerNote,
      ),
    ];

    return Card(
      key: const ValueKey('officer-submission-log-card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTwoColumn = constraints.maxWidth >= 860;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Laporan Hasil Terkirim',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    AssignmentStatusBadge(status: assignment.status),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: c.border),
                const SizedBox(height: 12),
                if (!isTwoColumn)
                  for (var i = 0; i < fieldRows.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    fieldRows[i],
                  ]
                else
                  for (var i = 0; i < fieldRows.length; i += 2) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: fieldRows[i]),
                        const SizedBox(width: 16),
                        Expanded(
                          child: i + 1 < fieldRows.length
                              ? fieldRows[i + 1]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                const SizedBox(height: 12),
                Divider(height: 1, color: c.border),
                const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.photo_library_outlined, size: 16, color: c.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Bukti Penanganan (${assignment.evidencePhotoPaths.length} foto)',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (assignment.evidencePhotoPaths.isEmpty)
              Text(
                'Tidak ada foto bukti terlampir.',
                style: TextStyle(color: c.textMuted, fontSize: 12),
              )
            else
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: assignment.evidencePhotoPaths.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final path = assignment.evidencePhotoPaths[index];
                    return InkWell(
                      onTap: () => _showPhotoPreview(context, path, index + 1),
                      borderRadius: BorderRadius.circular(
                        KotaKuLayout.radiusChip,
                      ),
                      child: Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          color: c.surfaceSubtle,
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusChip,
                          ),
                          border: Border.all(color: c.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: PlatformImage(
                          path: path,
                          fit: BoxFit.cover,
                          cacheWidth: 276,
                          errorBuilder: (_, _, _) => Center(
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    color: c.primary,
                                    size: 22,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Foto ${index + 1}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showPhotoPreview(BuildContext context, String path, int number) {
    final c = KotaKuColors.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Bukti Penanganan #$number',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Container(
                color: c.surfaceSubtle,
                child: PlatformImage(
                  path: path,
                  fit: BoxFit.contain,
                  cacheWidth: 1080,
                  errorBuilder: (_, _, _) => Center(
                    child: Text(
                      'Foto tidak dapat dimuat',
                      style: TextStyle(color: c.textSecondary, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogFieldRow extends StatelessWidget {
  const _LogFieldRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: c.textMuted),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String formatLogDateTime(DateTime dateTime) {
  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final local = dateTime.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = months[local.month - 1];
  final year = local.year;
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day $month $year, $hour:$minute';
}
