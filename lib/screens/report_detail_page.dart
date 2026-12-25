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
    widget.store.startWatchingComments(widget.reportId);
  }

  @override
  void dispose() {
    widget.store.stopWatchingComments(widget.reportId);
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
        final isAdminViewer =
            widget.currentUser != null &&
            widget.currentUser!.role == UserRole.admin &&
            !widget.currentUser!.isSuspended;
        final canEditOwn =
            !_isGuest &&
            report.isMine &&
            !report.isDeleted &&
            report.status == ReportStatus.reported &&
            report.assignment == null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Detail Laporan'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Opsi lainnya',
                onSelected: (action) => _handleMenuAction(action, report),
                itemBuilder: (context) => [
                  if (canEditOwn)
                    const PopupMenuItem(
                      key: ValueKey('report-menu-edit'),
                      value: 'edit',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit laporan'),
                      ),
                    ),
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
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                if (width < 600) {
                  return _buildMobileLayout(
                    context,
                    c,
                    report,
                    isAdminViewer: isAdminViewer,
                  );
                }

                final isWide = width >= 900;
                final maxContentWidth = isWide ? 1120.0 : 760.0;
                final horizontalPad = isWide ? 24.0 : 20.0;

                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          isWide ? 24 : 20,
                          horizontalPad,
                          28,
                        ),
                        children: [
                          Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxContentWidth,
                              ),
                              child: isWide
                                  ? _buildWideLayout(
                                      c,
                                      report,
                                      isAdminViewer: isAdminViewer,
                                    )
                                  : _buildMediumLayout(
                                      c,
                                      report,
                                      isAdminViewer: isAdminViewer,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStickyBottomBar(
                      context,
                      c,
                      maxContentWidth: maxContentWidth,
                      horizontalPadding: horizontalPad,
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    KotaKuColors c,
    CityReport report, {
    required bool isAdminViewer,
  }) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        _buildMediaSection(report, c),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBadgesWrap(report),
              const SizedBox(height: 12),
              _buildTitleText(report, c),
              ..._buildRolePanels(report, topSpacing: 12),
              const SizedBox(height: 10),
              _buildAuthorMetadataRow(report, c),
              const SizedBox(height: 14),
              _buildDescriptionText(report, c),
              const SizedBox(height: 16),
              _LocationCard(
                address: report.address,
                latitude: report.latitude,
                longitude: report.longitude,
              ),
              const SizedBox(height: 16),
              _buildVoteAndFlagRow(report, c),
              const SizedBox(height: KotaKuLayout.sectionGap),
              _ReportTimeline(
                status: report.status,
                createdAt: report.createdAt,
                assignment: report.assignment,
              ),
              const SizedBox(height: KotaKuLayout.sectionGap),
              _buildCommentsSection(
                report,
                c,
                isAdminViewer: isAdminViewer,
              ),
              const SizedBox(height: 12),
              _buildCommentInputOrGuestGate(context, c),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMediumLayout(
    KotaKuColors c,
    CityReport report, {
    required bool isAdminViewer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildMediaSection(report, c, rounded: true),
        const SizedBox(height: 20),
        _buildBadgesWrap(report),
        const SizedBox(height: 12),
        _buildTitleText(report, c),
        ..._buildRolePanels(report, topSpacing: 12),
        const SizedBox(height: 10),
        _buildAuthorMetadataRow(report, c),
        const SizedBox(height: 14),
        _buildDescriptionText(report, c),
        const SizedBox(height: 16),
        _LocationCard(
          address: report.address,
          latitude: report.latitude,
          longitude: report.longitude,
        ),
        const SizedBox(height: 16),
        _buildVoteAndFlagRow(report, c),
        const SizedBox(height: KotaKuLayout.sectionGap),
        _ReportTimeline(
          status: report.status,
          createdAt: report.createdAt,
          assignment: report.assignment,
        ),
        const SizedBox(height: KotaKuLayout.sectionGap),
        _buildCommentsSection(
          report,
          c,
          isAdminViewer: isAdminViewer,
        ),
      ],
    );
  }

  Widget _buildWideLayout(
    KotaKuColors c,
    CityReport report, {
    required bool isAdminViewer,
  }) {
    final rolePanels = _buildRolePanels(report, bottomSpacing: 16);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMediaSection(report, c, rounded: true),
              const SizedBox(height: 20),
              _buildBadgesWrap(report),
              const SizedBox(height: 12),
              _buildTitleText(report, c, fontSize: 20),
              const SizedBox(height: 12),
              _buildAuthorMetadataRow(report, c),
              const SizedBox(height: 16),
              _buildDescriptionText(report, c),
              const SizedBox(height: 18),
              _LocationCard(
                address: report.address,
                latitude: report.latitude,
                longitude: report.longitude,
              ),
              const SizedBox(height: 24),
              _buildCommentsSection(
                report,
                c,
                isAdminViewer: isAdminViewer,
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...rolePanels,
              _buildWideActionSummaryCard(report, c),
              const SizedBox(height: 16),
              _ReportTimeline(
                status: report.status,
                createdAt: report.createdAt,
                assignment: report.assignment,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBadgesWrap(CityReport report) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusBadge(status: report.status),
        CategoryBadge(category: report.category),
        SeverityBadge(severity: report.severity),
        if (report.isPinned) const PinnedBadge(),
      ],
    );
  }

  Widget _buildTitleText(
    CityReport report,
    KotaKuColors c, {
    double fontSize = 18,
  }) {
    return Text(
      report.title,
      style: TextStyle(
        color: c.textPrimary,
        fontSize: fontSize,
        height: 1.3,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildDescriptionText(CityReport report, KotaKuColors c) {
    return Text(
      report.description,
      style: TextStyle(
        color: c.textPrimary,
        fontSize: 14,
        height: 1.5,
      ),
    );
  }

  List<Widget> _buildRolePanels(
    CityReport report, {
    double topSpacing = 0,
    double bottomSpacing = 0,
  }) {
    final panels = <Widget>[];
    if (widget.currentUser?.role == UserRole.operator &&
        !(widget.currentUser?.isSuspended ?? true)) {
      if (topSpacing > 0) panels.add(SizedBox(height: topSpacing));
      panels.add(
        _OperatorActionPanel(
          report: report,
          operatorUser: widget.currentUser!,
          availableOfficers: widget.availableOfficers,
          store: widget.store,
        ),
      );
      if (bottomSpacing > 0) panels.add(SizedBox(height: bottomSpacing));
    }
    if (widget.currentUser?.role == UserRole.admin &&
        !(widget.currentUser?.isSuspended ?? true) &&
        !report.isDeleted) {
      if (topSpacing > 0) panels.add(SizedBox(height: topSpacing));
      panels.add(
        _AdminPinPanel(
          report: report,
          adminUser: widget.currentUser!,
          store: widget.store,
        ),
      );
      if (bottomSpacing > 0) panels.add(SizedBox(height: bottomSpacing));
    }
    return panels;
  }

  Widget _buildAuthorMetadataRow(CityReport report, KotaKuColors c) {
    return Row(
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
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVoteAndFlagRow(CityReport report, KotaKuColors c) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('detail-upvote-button'),
            onPressed: (_isGuest || report.isMine)
                ? null
                : () => widget.store.toggleUpvote(report.id),
            style: OutlinedButton.styleFrom(
              backgroundColor: report.isUpvoted ? c.primarySoft : c.surface,
              foregroundColor: report.isUpvoted ? c.primary : c.textPrimary,
              side: BorderSide(
                color: report.isUpvoted ? c.primary : c.border,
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
    );
  }

  Widget _buildWideActionSummaryCard(CityReport report, KotaKuColors c) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.thumb_up_alt_outlined,
                        size: 16,
                        color: c.primary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${report.votes} dukungan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${report.effectiveCommentsCount} komentar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildVoteAndFlagRow(report, c),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsSection(
    CityReport report,
    KotaKuColors c, {
    required bool isAdminViewer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: c.surfaceSubtle,
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
              ),
              child: Text(
                '${report.effectiveCommentsCount}',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
                style: TextStyle(color: c.textMuted, fontSize: 13),
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < report.comments.length; i++) ...[
                  _CommentTile(
                    report.comments[i],
                    onAdminDelete:
                        isAdminViewer && report.comments[i].id.isNotEmpty
                        ? () => _confirmAdminDeleteComment(
                            report,
                            report.comments[i],
                          )
                        : null,
                    onFlag:
                        !_isGuest &&
                            !isAdminViewer &&
                            report.comments[i].id.isNotEmpty &&
                            (report.comments[i].authorId.isEmpty ||
                                report.comments[i].authorId !=
                                    widget.currentUser?.id)
                        ? () =>
                              _showFlagDialog(report, comment: report.comments[i])
                        : null,
                  ),
                  if (i < report.comments.length - 1)
                    const Divider(height: 1, indent: 56),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStickyBottomBar(
    BuildContext context,
    KotaKuColors c, {
    required double maxContentWidth,
    required double horizontalPadding,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 10,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: _buildCommentInputOrGuestGate(context, c),
          ),
        ),
      ),
    );
  }

  Widget _buildCommentInputOrGuestGate(BuildContext context, KotaKuColors c) {
    if (_isGuest) {
      return Card(
        key: const ValueKey('guest-comment-gate'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 20, color: c.primary),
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
                  key: const ValueKey('detail-guest-login-button'),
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
      );
    }

    return Row(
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
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
              ),
            ),
            onPressed: _sendComment,
            icon: const Icon(Icons.send_rounded, size: 20),
          ),
        ),
      ],
    );
  }

  Widget _buildMediaSection(
    CityReport report,
    KotaKuColors c, {
    bool rounded = false,
  }) {
    final evidencePhotos = report.assignment?.evidencePhotoPaths ?? const [];
    final Widget media = (evidencePhotos.isNotEmpty && report.photoPath != null)
        ? BeforeAfterSlider(
            beforePath: report.photoPath!,
            afterPath: evidencePhotos.first,
          )
        : _ReportPhoto(report: report, rounded: rounded);

    if (!rounded) return media;

    return ClipRRect(
      borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
      child: Stack(
        children: [
          media,
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
                  border: Border.all(color: c.border, width: 1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
      case 'edit':
        await _showEditOwnReportSheet(report);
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

  Future<void> _showEditOwnReportSheet(CityReport report) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _EditOwnReportSheet(
        store: widget.store,
        report: report,
      ),
    );
    if (saved == true && mounted) {
      _showMessage('Perubahan laporan berhasil disimpan.');
    }
  }

  Future<void> _confirmAdminDeleteComment(
    CityReport report,
    ReportComment comment,
  ) async {
    final adminUser = widget.currentUser;
    if (adminUser == null || adminUser.role != UserRole.admin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus komentar ini?'),
        content: const Text(
          'Komentar akan diganti menjadi penanda terhapus di forum publik.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const ValueKey('confirm-admin-delete-comment'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = widget.store.softDeleteCommentByAdmin(
      reportId: report.id,
      commentId: comment.id,
      adminUser: adminUser,
    );
    if (!mounted) return;
    _showMessage(
      ok
          ? 'Komentar berhasil dihapus oleh Admin.'
          : 'Komentar tidak dapat dihapus saat ini.',
    );
  }

  Future<void> _showFlagDialog(
    CityReport report, {
    ReportComment? comment,
  }) async {
    if (_isGuest) return;
    final isComment = comment != null;
    String reason = 'Spam';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isComment ? 'Laporkan Komentar' : 'Laporkan Konten'),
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
        commentId: comment?.id,
        contentPreview: comment?.message,
      );
      _showMessage(
        isComment
            ? 'Komentar telah dilaporkan untuk ditinjau.'
            : 'Laporan konten "${report.title}" telah dikirim untuk ditinjau.',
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
  const _ReportPhoto({
    required this.report,
    this.rounded = false,
  });

  final CityReport report;
  final bool rounded;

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
        border: rounded
            ? null
            : Border(bottom: BorderSide(color: c.border, width: 1)),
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
  const _CommentTile(
    this.comment, {
    this.onFlag,
    this.onAdminDelete,
  });

  final ReportComment comment;
  final VoidCallback? onFlag;
  final VoidCallback? onAdminDelete;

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
                    if (onAdminDelete != null)
                      IconButton(
                        key: ValueKey('admin-delete-comment-${comment.id}'),
                        tooltip: 'Hapus komentar',
                        onPressed: onAdminDelete,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: c.danger,
                        ),
                      )
                    else if (onFlag != null)
                      IconButton(
                        key: ValueKey('flag-comment-${comment.id}'),
                        tooltip: 'Laporkan komentar',
                        onPressed: onFlag,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        icon: Icon(
                          Icons.flag_outlined,
                          size: 17,
                          color: c.textMuted,
                        ),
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

class _EditOwnReportSheet extends StatefulWidget {
  const _EditOwnReportSheet({
    required this.store,
    required this.report,
  });

  final CitizenStore store;
  final CityReport report;

  @override
  State<_EditOwnReportSheet> createState() => _EditOwnReportSheetState();
}

class _EditOwnReportSheetState extends State<_EditOwnReportSheet> {
  static const List<String> _categories = [
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
    'Pohon Tumbang',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _addressController;
  late final TextEditingController _descriptionController;
  late String _category;
  late int _severity;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.report.title);
    _addressController = TextEditingController(text: widget.report.address);
    _descriptionController =
        TextEditingController(text: widget.report.description);
    _category = widget.report.category;
    _severity = widget.report.severity.clamp(1, 5);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    final result = await widget.store.updateOwnReportAsync(
      reportId: widget.report.id,
      title: _titleController.text,
      description: _descriptionController.text,
      category: _category,
      address: _addressController.text,
      severity: _severity,
    );
    if (!mounted) return;
    if (result.success) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _errorMessage =
          result.errorMessage ?? 'Gagal menyimpan perubahan laporan.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final categoryItems = _categories.contains(_category)
        ? _categories
        : [_category, ..._categories];

    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Edit Laporan',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('edit-report-title-field'),
                controller: _titleController,
                enabled: !_saving,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Judul Masalah',
                  counterText: '',
                ),
                validator: (v) {
                  final clean = (v ?? '').trim();
                  if (clean.length < 5) {
                    return 'Judul minimal 5 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const ValueKey('edit-report-category-field'),
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categoryItems
                    .map(
                      (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value != null) setState(() => _category = value);
                      },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('edit-report-address-field'),
                controller: _addressController,
                enabled: !_saving,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Alamat / Lokasi',
                  counterText: '',
                ),
                validator: (v) {
                  final clean = (v ?? '').trim();
                  if (clean.length < 3) {
                    return 'Alamat minimal 3 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('edit-report-description-field'),
                controller: _descriptionController,
                enabled: !_saving,
                minLines: 3,
                maxLines: 5,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi Masalah',
                  counterText: '',
                ),
                validator: (v) {
                  final clean = (v ?? '').trim();
                  if (clean.length < 10) {
                    return 'Deskripsi minimal 10 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Text(
                'Tingkat Keparahan',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var level = 1; level <= 5; level++)
                    ChoiceChip(
                      label: Text('$level · ${CityReport.severityLabelOf(level)}'),
                      selected: _severity == level,
                      onSelected: _saving
                          ? null
                          : (_) => setState(() => _severity = level),
                    ),
                ],
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: TextStyle(
                    color: c.danger,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('edit-report-save-button'),
                      onPressed: _saving ? null : _submit,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
        ),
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

