import 'dart:io';

import 'package:flutter/material.dart';

import '../app/kotaku_app.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';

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
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final matches = widget.store.reports.where(
          (report) => report.id == widget.reportId,
        );
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Laporan tidak ditemukan.')),
          );
        }
        final report = matches.first;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Detail laporan'),
            actions: [
              PopupMenuButton<String>(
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
                  if (report.isMine &&
                      report.status == ReportStatus.reported &&
                      report.comments.isEmpty)
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.delete_outline_rounded),
                        title: Text('Hapus laporan'),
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
                      title: Text('Bagikan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _ReportPhoto(report: report),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _CategoryTag(report.category),
                        _StatusTag(report.status),
                        if (report.isPinned) const _PinnedTag(),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      report.title,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 22,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          color: muted,
                          size: 17,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          report.isAnonymous
                              ? 'Warga Anonim'
                              : report.isMine
                              ? widget.store.activeUserName
                              : 'Warga Kota',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.access_time_rounded,
                          color: muted,
                          size: 15,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _dateLabel(report.createdAt),
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _SeverityIndicator(severity: report.severity),
                    const SizedBox(height: 18),
                    Text(
                      report.description,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _LocationCard(address: report.address),
                    const SizedBox(height: 18),
                    if (report.status != ReportStatus.reported)
                      _Timeline(status: report.status),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: report.isMine
                                ? null
                                : () => widget.store.toggleUpvote(report.id),
                            icon: Icon(
                              report.isUpvoted
                                  ? Icons.thumb_up_alt_rounded
                                  : Icons.thumb_up_alt_outlined,
                              size: 18,
                            ),
                            label: Text('Dukung  ${report.votes}'),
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
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Text(
                          'Diskusi',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '${report.comments.length}',
                          style: const TextStyle(color: muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (report.comments.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          'Belum ada komentar. Mulai diskusi dengan sopan.',
                          style: TextStyle(color: muted),
                        ),
                      )
                    else
                      ...report.comments.map(_CommentTile.new),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                        IconButton.filled(
                          tooltip: 'Kirim komentar',
                          onPressed: _sendComment,
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Jaga diskusi tetap relevan dan saling menghormati.',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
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
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus laporan?'),
            content: const Text(
              'Laporan ini masih berstatus Dilaporkan dan belum memiliki '
              'komentar warga lain.',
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
        _showMessage('Berbagi laporan tersedia setelah integrasi aplikasi.');
    }
  }

  Future<void> _showFlagDialog(CityReport report) async {
    String reason = 'Spam';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Laporkan konten'),
          content: DropdownButtonFormField<String>(
            initialValue: reason,
            decoration: const InputDecoration(labelText: 'Alasan'),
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
      _showMessage('Flag "${report.title}" dicatat pada mode demo.');
    }
  }

  Future<void> _showAppealDialog() async {
    final controller = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sanggah hasil'),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 4,
          maxLength: 300,
          decoration: const InputDecoration(
            hintText: 'Jelaskan alasan sanggahan...',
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
            child: const Text('Kirim sanggahan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (sent == true && mounted) {
      _showMessage('Sanggahan masuk ke antrean demo.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _ReportPhoto extends StatelessWidget {
  const _ReportPhoto({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    if (report.photoPath != null) {
      return Image.file(
        File(report.photoPath!),
        width: double.infinity,
        height: 250,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      height: 220,
      color: const Color(0xFFE4F1EE),
      child: const Center(
        child: Icon(Icons.photo_outlined, color: teal, size: 60),
      ),
    );
  }
}

class _CategoryTag extends StatelessWidget {
  const _CategoryTag(this.category);

  final String category;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(category),
    labelStyle: const TextStyle(color: teal, fontSize: 11),
    backgroundColor: const Color(0xFFE8F4F2),
    side: BorderSide.none,
    visualDensity: VisualDensity.compact,
  );
}

class _StatusTag extends StatelessWidget {
  const _StatusTag(this.status);

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ReportStatus.reported => const Color(0xFF64748B),
      ReportStatus.inProgress => const Color(0xFFF59E0B),
      ReportStatus.done => const Color(0xFF16A34A),
      ReportStatus.cannotResolve => const Color(0xFFDC2626),
    };
    return Chip(
      avatar: Icon(Icons.circle, size: 8, color: color),
      label: Text(status.label),
      labelStyle: TextStyle(color: color, fontSize: 11),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _PinnedTag extends StatelessWidget {
  const _PinnedTag();

  @override
  Widget build(BuildContext context) => const Chip(
    avatar: Icon(Icons.push_pin_rounded, size: 13, color: Color(0xFF9A6700)),
    label: Text('Darurat'),
    labelStyle: TextStyle(color: Color(0xFF805500), fontSize: 11),
    backgroundColor: Color(0xFFFFF3D6),
    side: BorderSide.none,
    visualDensity: VisualDensity.compact,
  );
}

class _SeverityIndicator extends StatelessWidget {
  const _SeverityIndicator({required this.severity});

  final int severity;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('Urgensi', style: TextStyle(color: muted, fontSize: 12)),
        const SizedBox(width: 10),
        for (var index = 1; index <= 5; index++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(
              Icons.circle,
              size: 11,
              color: index <= severity ? _severityColor(severity) : border,
            ),
          ),
        Text('$severity/5', style: const TextStyle(color: muted, fontSize: 12)),
      ],
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.address});

  final String address;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F6F5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, color: teal),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lokasi laporan',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 3),
                Text(
                  address,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.map_outlined, color: teal),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final stages = [
      ('Dilaporkan', true),
      ('Diproses', status != ReportStatus.reported),
      if (status == ReportStatus.done || status == ReportStatus.cannotResolve)
        (status.label, true),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Perkembangan laporan',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < stages.length; index++)
              Row(
                children: [
                  Icon(
                    stages[index].$2
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: stages[index].$2 ? teal : muted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    stages[index].$1,
                    style: TextStyle(
                      color: stages[index].$2 ? ink : muted,
                      fontSize: 13,
                      fontWeight: stages[index].$2
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFFE8F4F2),
            child: Text(
              comment.author.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                color: teal,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comment.author,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  comment.message,
                  style: const TextStyle(color: ink, height: 1.4),
                ),
                const SizedBox(height: 3),
                Text(
                  _dateLabel(comment.createdAt),
                  style: const TextStyle(color: muted, fontSize: 11),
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
  if (severity < 3) return const Color(0xFF22A06B);
  if (severity < 5) return const Color(0xFFF59E0B);
  return const Color(0xFFEF4444);
}

String _dateLabel(DateTime date) {
  final duration = DateTime.now().difference(date);
  if (duration.inMinutes < 60) return '${duration.inMinutes} menit lalu';
  if (duration.inHours < 24) return '${duration.inHours} jam lalu';
  return '${duration.inDays} hari lalu';
}
