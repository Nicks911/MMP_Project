import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/before_after_slider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/platform_image.dart';
import '../widgets/report_status_style.dart';
import '../widgets/soft_deleted_block.dart';
import 'operator_assignment_page.dart';
import 'operator_verification_page.dart';

/// Report Detail Page matching `design.md` Section 6.2 #9:
/// - AppBar: back button + 3-dot menu (Share, Export PDF, Flag, Delete if owned)
/// - Media: main photo or BeforeAfterSlider if verified evidence photos exist
/// - Badges: StatusBadge, CategoryBadge, SeverityBadge, PinnedBadge
/// - Title (18 sp), time, reporter name (or Warga Anonim)
/// - AI Summary 1-line box with left teal accent border
/// - Description text
/// - Location block: address, compass direction, 'Petunjuk Arah' button
/// - Context action bar: Upvote button with count + comments count + Flag
/// - Panel Operator (when viewed by an active Operator)
/// - ReportTimeline with vertical 2 px connecting line
/// - Comments list with soft-deleted support + sticky comment bar
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({
    super.key,
    required this.store,
    required this.reportId,
    this.currentUser,
    this.availableOfficers = const [],
    this.onRequestLogin,
  });

  final CitizenStore store;
  final String reportId;
  final AppUser? currentUser;
  final List<AppUser> availableOfficers;
  final VoidCallback? onRequestLogin;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final _commentController = TextEditingController();

  bool get _isGuest =>
      (widget.currentUser?.isGuest ?? false) || widget.store.isGuest;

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
                  if (!_isGuest)
                    const PopupMenuItem(
                      value: 'flag',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.flag_outlined),
                        title: Text('Laporkan konten'),
                      ),
                    ),
                  if (!_isGuest &&
                      report.isMine &&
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
                  const PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.share_outlined),
                      title: Text('Bagikan laporan'),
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
                          SeverityBadge(severity: report.severity),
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
                      if (widget.currentUser?.role == UserRole.operator &&
                          !(widget.currentUser?.isSuspended ?? true)) ...[
                        const SizedBox(height: 12),
                        _OperatorActionPanel(
                          report: report,
                          operatorUser: widget.currentUser!,
                          availableOfficers: widget.availableOfficers,
                          store: widget.store,
                        ),
                      ],
                      if (widget.currentUser?.role == UserRole.admin &&
                          !(widget.currentUser?.isSuspended ?? true) &&
                          !report.isDeleted) ...[
                        const SizedBox(height: 12),
                        _AdminPinPanel(
                          report: report,
                          adminUser: widget.currentUser!,
                          store: widget.store,
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          AuthorAvatar(
                            name: report.displayAuthorName,
                            initials: report.authorInitials,
                            photoUrl: report.authorPhotoUrl,
                            isAnonymous: report.isAnonymous,
                            size: 34,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      report.isMine && !report.isAnonymous
                                          ? widget.store.activeUserName
                                          : report.displayAuthorName,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      report.authorHandle,
                                      style: TextStyle(
                                        color: c.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${formatReportDateTime(report.createdAt)} · ${_dateLabel(report.createdAt)} · ${report.shortCode}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
                              key: const ValueKey('detail-upvote-button'),
                              onPressed: (_isGuest || report.isMine)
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
                          if (!_isGuest) ...[
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () => _showFlagDialog(report),
                              icon: const Icon(Icons.flag_outlined, size: 18),
                              label: const Text('Laporkan'),
                            ),
                          ],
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
                      if (_isGuest)
                        Card(
                          key: const ValueKey('guest-comment-gate'),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 20,
                                  color: c.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Masuk untuk mendukung laporan, menulis komentar, atau membalas diskusi.',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                if (widget.onRequestLogin != null) ...[
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    key: const ValueKey(
                                      'detail-guest-login-button',
                                    ),
                                    onPressed: widget.onRequestLogin,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                    ),
                                    child: const Text('Masuk'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      else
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
                                textCapitalization:
                                    TextCapitalization.sentences,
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
    if (_isGuest) return;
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
      case 'share':
        final summary =
            '[KotaKu Lapor ${report.shortCode}] ${report.title}\n'
            'Status: ${report.status.label} · Kategori: ${report.category}\n'
            'Lokasi: ${report.address}';
        await Clipboard.setData(ClipboardData(text: summary));
        if (mounted) {
          _showMessage('Ringkasan laporan "${report.title}" disalin.');
        }
    }
  }

  Future<void> _showFlagDialog(CityReport report) async {
    if (_isGuest) return;
    String reason = 'Spam';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Laporkan Konten'),
          content: DropdownButtonFormField<String>(
            initialValue: reason,
            decoration: const InputDecoration(labelText: 'Alasan Pelaporan'),
            items: ['Spam', 'Hoaks', 'Tidak pantas', 'Duplikat']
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
              key: const ValueKey('flag-submit-button'),
              onPressed: () => Navigator.pop(context, reason),
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      widget.store.flagReport(
        reportId: report.id,
        reason: selected,
        reporterId: widget.currentUser?.id,
        reporterName: widget.currentUser?.name,
      );
      _showMessage(
        'Laporan konten "${report.title}" telah dikirim untuk ditinjau.',
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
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
                        '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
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
                onPressed: () async {
                  final url =
                      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
                  await Clipboard.setData(ClipboardData(text: url));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tautan lokasi disalin ke papan klip.'),
                    ),
                  );
                },
                icon: const Icon(Icons.directions_outlined, size: 18),
                label: const Text('Salin Tautan Peta'),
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

String _dateLabel(DateTime date) => formatReportTimeAgo(date);

class _OperatorActionPanel extends StatelessWidget {
  const _OperatorActionPanel({
    required this.report,
    required this.operatorUser,
    required this.availableOfficers,
    required this.store,
  });

  final CityReport report;
  final AppUser operatorUser;
  final List<AppUser> availableOfficers;
  final CitizenStore store;

  void _openAssignment(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OperatorAssignmentPage(
          store: store,
          reportId: report.id,
          operatorUser: operatorUser,
          availableOfficers: availableOfficers,
        ),
      ),
    );
  }

  void _openVerification(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OperatorVerificationPage(
          store: store,
          reportId: report.id,
          operatorUser: operatorUser,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final assignment = report.assignment;
    final canAssign =
        report.status == ReportStatus.reported ||
        (report.status == ReportStatus.inProgress &&
            (assignment == null ||
                assignment.status == AssignmentStatus.pendingAcceptance));

    return Card(
      key: const ValueKey('operator-detail-panel'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.assignment_ind_outlined,
                      size: 18,
                      color: c.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Panel Operator',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (assignment != null)
                  AssignmentStatusBadge(status: assignment.status),
              ],
            ),
            const SizedBox(height: 10),
            if (assignment == null) ...[
              Text(
                report.status == ReportStatus.reported
                    ? 'Laporan ini belum ditugaskan ke Petugas lapangan. Pilih '
                        'Petugas aktif untuk mulai memproses laporan.'
                    : 'Laporan belum memiliki data penugasan Petugas.',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ] else ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AssignmentPriorityBadge(priority: assignment.priority),
                  if (assignment.outcome != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceSubtle,
                        borderRadius: BorderRadius.circular(
                          KotaKuLayout.radiusChip,
                        ),
                      ),
                      child: Text(
                        assignment.outcome!.label,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Petugas: ${assignment.officerName}',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (assignment.operatorInstruction.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Instruksi: ${assignment.operatorInstruction}',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
              if (assignment.status == AssignmentStatus.needsRevision &&
                  assignment.revisionNote.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Catatan revisi: ${assignment.revisionNote}',
                  style: TextStyle(
                    color: c.danger,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            if (assignment?.status == AssignmentStatus.awaitingVerification)
              FilledButton.icon(
                key: const ValueKey('operator-open-verification-button'),
                onPressed: () => _openVerification(context),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Verifikasi Bukti Petugas'),
              )
            else if (canAssign)
              FilledButton.icon(
                key: const ValueKey('operator-open-assign-button'),
                onPressed: () => _openAssignment(context),
                icon: const Icon(Icons.assignment_ind_outlined),
                label: Text(
                  assignment == null
                      ? 'Tugaskan ke Petugas'
                      : 'Ubah Penugasan Petugas',
                ),
              )
            else if (assignment != null)
              OutlinedButton.icon(
                key: const ValueKey('operator-open-verification-button'),
                onPressed: () => _openVerification(context),
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(
                  assignment.status == AssignmentStatus.verified
                      ? 'Lihat Hasil Verifikasi'
                      : 'Lihat Detail Penugasan',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdminPinPanel extends StatelessWidget {
  const _AdminPinPanel({
    required this.report,
    required this.adminUser,
    required this.store,
  });

  final CityReport report;
  final AppUser adminUser;
  final CitizenStore store;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isPinned = report.isPinned;
    return Card(
      key: const ValueKey('admin-detail-panel'),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: isPinned ? c.primary : UserRole.admin.color,
              width: 3,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    size: 18,
                    color: isPinned ? c.primary : c.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isPinned
                          ? 'Laporan ini disematkan sebagai prioritas di umpan.'
                          : 'Sematkan laporan darurat agar tampil prioritas di umpan.',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                key: const ValueKey('admin-detail-pin-button'),
                onPressed: () {
                  final ok = store.toggleReportPinByAdmin(
                    reportId: report.id,
                    adminUser: adminUser,
                  );
                  if (!ok) return;
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          isPinned
                              ? 'Sematan laporan dilepas.'
                              : 'Laporan disematkan sebagai prioritas.',
                        ),
                      ),
                    );
                },
                icon: Icon(
                  isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                  size: 16,
                ),
                label: Text(isPinned ? 'Lepas Sematan' : 'Sematkan Laporan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

