import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/before_after_slider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/platform_image.dart';
import '../widgets/report_status_style.dart';
import '../widgets/soft_deleted_block.dart';

/// Report Detail Page matching `design.md` Section 6.2 #9:
/// - AppBar: back button + 3-dot menu (Share, Export PDF, Flag, Delete if owned)
/// - Media: main photo or BeforeAfterSlider if verified evidence photos exist
/// - Badges: StatusBadge, CategoryBadge, SeverityBadge, PinnedBadge
/// - Title (18 sp), time, reporter name (or Warga Anonim)
/// - AI Summary 1-line box with left teal accent border
/// - Description text
/// - Location block: address, compass direction, 'Petunjuk Arah' button
/// - Context action bar: Upvote button with count + comments count + Flag
/// - ReportTimeline with vertical 2 px connecting line
/// - Comments list with soft-deleted support + sticky comment bar
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({
    super.key,
    required this.store,
    required this.reportId,
  });

  final CitizenStore store;
  final String reportId;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.store.loadComments(widget.reportId);
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final matches = widget.store.reports.where(
          (report) => report.id == widget.reportId,
        );
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Laporan')),
            body: const EmptyStateView(
              icon: Icons.description_outlined,
              title: 'Laporan tidak ditemukan',
              message: 'Laporan mungkin telah dihapus atau tidak tersedia.',
            ),
          );
        }
        final report = matches.first;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Detail Laporan'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Opsi lainnya',
                onSelected: (action) => _handleMenuAction(action, report),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'flag',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.flag_outlined),
                      title: Text('Laporkan konten'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'pdf',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.picture_as_pdf_outlined),
                      title: Text('Ekspor PDF'),
                    ),
                  ),
                  if (report.isMine &&
                      report.status == ReportStatus.reported &&
                      report.effectiveCommentsCount == 0)
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.delete_outline_rounded,
                          color: c.danger,
                        ),
                        title: Text(
                          'Hapus laporan',
                          style: TextStyle(color: c.danger),
                        ),
                      ),
                    ),
                  if (report.status == ReportStatus.done ||
                      report.status == ReportStatus.cannotResolve)
                    const PopupMenuItem(
                      value: 'appeal',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.replay_rounded),
                        title: Text('Sanggah hasil'),
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.share_outlined),
                      title: Text('Bagikan ke WhatsApp'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                _buildMediaSection(report),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusBadge(status: report.status),
                          CategoryBadge(category: report.category),
                          _SeverityBadge(severity: report.severity),
                          if (report.isPinned) const PinnedBadge(),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        report.title,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 18,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_outline_rounded,
                                color: c.textMuted,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                report.isAnonymous
                                    ? 'Warga Anonim'
                                    : report.isMine
                                    ? widget.store.activeUserName
                                    : 'Warga Kota',
                                style: TextStyle(
                                  color: c.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                color: c.textMuted,
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _dateLabel(report.createdAt),
                                style: TextStyle(
                                  color: c.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _AiSummaryBox(report: report),
                      const SizedBox(height: 14),
                      Text(
                        report.description,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _LocationCard(
                        address: report.address,
                        latitude: report.latitude,
                        longitude: report.longitude,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: report.isMine
                                  ? null
                                  : () => widget.store.toggleUpvote(report.id),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: report.isUpvoted
                                    ? c.primarySoft
                                    : c.surface,
                                foregroundColor: report.isUpvoted
                                    ? c.primary
                                    : c.textPrimary,
                                side: BorderSide(
                                  color: report.isUpvoted
                                      ? c.primary
                                      : c.border,
                                ),
                              ),
                              icon: Icon(
                                report.isUpvoted
                                    ? Icons.thumb_up_alt_rounded
                                    : Icons.thumb_up_alt_outlined,
                                size: 18,
                              ),
                              label: Text('Dukung (${report.votes})'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => _showFlagDialog(report),
                            icon: const Icon(Icons.flag_outlined, size: 18),
                            label: const Text('Flag'),
                          ),
                        ],
                      ),
                      const SizedBox(height: KotaKuLayout.sectionGap),
                      _ReportTimeline(
                        status: report.status,
                        createdAt: report.createdAt,
                        assignment: report.assignment,
                      ),
                      const SizedBox(height: KotaKuLayout.sectionGap),
                      Row(
                        children: [
                          Text(
                            'Komentar',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceSubtle,
                              borderRadius: BorderRadius.circular(
                                KotaKuLayout.radiusChip,
                              ),
                            ),
                            child: Text(
                              '${report.effectiveCommentsCount}',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (report.comments.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              'Belum ada komentar pada laporan ini.',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        )
                      else
                        Card(
                          child: Column(
                            children: [
                              for (var i = 0; i < report.comments.length; i++) ...[
                                _CommentTile(report.comments[i]),
                                if (i < report.comments.length - 1)
                                  const Divider(height: 1, indent: 56),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              key: const ValueKey('comment-input'),
                              controller: _commentController,
                              minLines: 1,
                              maxLines: 3,
                              maxLength: 300,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                hintText: 'Tulis komentar...',
                                counterText: '',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 48,
                            width: 48,
                            child: IconButton.filled(
                              tooltip: 'Kirim komentar',
                              style: IconButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    KotaKuLayout.radiusButton,
                                  ),
                                ),
                              ),
                              onPressed: _sendComment,
                              icon: const Icon(Icons.send_rounded, size: 20),
                            ),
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
      },
    );
  }

  Widget _buildMediaSection(CityReport report) {
    final evidencePhotos = report.assignment?.evidencePhotoPaths ?? const [];
    if (evidencePhotos.isNotEmpty && report.photoPath != null) {
      return BeforeAfterSlider(
        beforePath: report.photoPath!,
        afterPath: evidencePhotos.first,
      );
    }

    return _ReportPhoto(report: report);
  }

  void _sendComment() {
    final message = _commentController.text.trim();
    if (message.isEmpty) return;
    if (message.length > 300) {
      _showMessage('Komentar maksimal 300 karakter.');
      return;
    }
    widget.store.addComment(widget.reportId, message);
    _commentController.clear();
    FocusScope.of(context).unfocus();
  }

  Future<void> _handleMenuAction(String action, CityReport report) async {
    switch (action) {
      case 'flag':
        await _showFlagDialog(report);
      case 'pdf':
        _showMessage('Ekspor PDF berhasil disimulasikan (pdf_export.pdf).');
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus laporan?'),
            content: const Text(
              'Laporan masih berstatus Dilaporkan dan belum memiliki komentar.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) {
          widget.store.removeReport(report.id);
          Navigator.of(context).pop();
        }
      case 'appeal':
        await _showAppealDialog();
      case 'share':
        _showMessage('Membuka dialog berbagi ke WhatsApp...');
    }
  }

  Future<void> _showFlagDialog(CityReport report) async {
    String reason = 'Spam';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Laporkan Konten'),
          content: DropdownButtonFormField<String>(
            initialValue: reason,
            decoration: const InputDecoration(labelText: 'Alasan Flag'),
            items: ['Spam', 'Hoaks', 'Tidak pantas']
                .map(
                  (option) =>
                      DropdownMenuItem(value: option, child: Text(option)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setDialogState(() => reason = value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, reason),
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      _showMessage(
        'Flag "${report.title}" dicatat untuk ditinjau oleh Operator & Admin.',
      );
    }
  }

  Future<void> _showAppealDialog() async {
    final controller = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sanggah Hasil'),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 4,
          maxLength: 300,
          decoration: const InputDecoration(
            hintText: 'Jelaskan alasan sanggahan Anda...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, controller.text.trim().isNotEmpty),
            child: const Text('Kirim Sanggahan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (sent == true && mounted) {
      _showMessage('Sanggahan berhasil dikirim ke Operator.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _AiSummaryBox extends StatelessWidget {
  const _AiSummaryBox({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        border: Border(
          left: BorderSide(color: c.primary, width: 3.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_rounded, color: c.primary, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Ringkasan AI: ${report.category} berkeparahan ${report.severity}/5. Kondisi perlu penanganan unit teknis.',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportPhoto extends StatelessWidget {
  const _ReportPhoto({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: report.photoPath != null
          ? PlatformImage(
              path: report.photoPath!,
              width: double.infinity,
              fit: BoxFit.cover,
              cacheWidth: 1080,
              errorBuilder: (_, _, _) => _placeholder(c),
            )
          : _placeholder(c),
    );
  }

  Widget _placeholder(KotaKuColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        border: Border(bottom: BorderSide(color: c.border, width: 1)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            reportCategoryIcon(report.category),
            color: c.primary,
            size: 40,
          ),
          const SizedBox(height: 6),
          Text(
            report.category,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeverityBadge extends StatelessWidget {
  const _SeverityBadge({required this.severity});

  final int severity;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final fg = _severityColor(severity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.priority_high_rounded, size: 14, color: fg),
          const SizedBox(width: 3),
          Text(
            'Keparahan $severity/5',
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String address;
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
                  ),
                  child: Icon(
                    Icons.location_on_outlined,
                    color: c.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lokasi Laporan',
                        style: TextStyle(color: c.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        address,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)} · Timur Laut 45°',
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Petunjuk arah ke ($latitude, $longitude)'),
                    ),
                  );
                },
                icon: const Icon(Icons.directions_outlined, size: 18),
                label: const Text('Petunjuk Arah'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vertical timeline with 2 px connecting line on the left (`design.md` Section 5).
class _ReportTimeline extends StatelessWidget {
  const _ReportTimeline({
    required this.status,
    required this.createdAt,
    this.assignment,
  });

  final ReportStatus status;
  final DateTime createdAt;
  final OfficerAssignment? assignment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final stages = <(String, String, bool)>[
      ('Dilaporkan', 'Warga mengirim laporan · ${_dateLabel(createdAt)}', true),
      (
        'Diproses',
        status == ReportStatus.reported
            ? 'Menunggu penugasan Operator'
            : 'Ditugaskan oleh Operator ke Petugas ${assignment?.officerName ?? 'lapangan'}',
        status != ReportStatus.reported,
      ),
      if (status == ReportStatus.done || status == ReportStatus.cannotResolve)
        (
          status.label,
          'Diverifikasi oleh Operator',
          true,
        ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Linimasa Status',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < stages.length; index++)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 22,
                      child: Column(
                        children: [
                          Icon(
                            stages[index].$3
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: stages[index].$3 ? c.primary : c.border,
                          ),
                          if (index < stages.length - 1)
                            Expanded(
                              child: Container(
                                width: 2,
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                color: stages[index + 1].$3
                                    ? c.primary
                                    : c.border,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: index < stages.length - 1 ? 14 : 0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stages[index].$1,
                              style: TextStyle(
                                color: stages[index].$3
                                    ? c.textPrimary
                                    : c.textMuted,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stages[index].$2,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _CommentTile extends StatelessWidget {
  const _CommentTile(this.comment);

  final ReportComment comment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isSoftDeleted =
        comment.isDeleted || comment.message.contains('<telah dihapus admin>');

    if (isSoftDeleted) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SoftDeletedBlock(isCompact: true),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: c.primarySoft,
            child: Text(
              comment.author.substring(0, 1).toUpperCase(),
              style: TextStyle(
                color: c.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        comment.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      _dateLabel(comment.createdAt),
                      style: TextStyle(color: c.textMuted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment.message,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    height: 1.45,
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

Color _severityColor(int severity) {
  if (severity < 3) return const Color(0xFF166534);
  if (severity < 5) return const Color(0xFF92400E);
  return const Color(0xFFB91C1C);
}

String _dateLabel(DateTime date) {
  final duration = DateTime.now().difference(date);
  if (duration.inMinutes < 1) return 'Baru saja';
  if (duration.inMinutes < 60) return '${duration.inMinutes} mnt lalu';
  if (duration.inHours < 24) return '${duration.inHours} jam lalu';
  return '${duration.inDays} hari lalu';
}
