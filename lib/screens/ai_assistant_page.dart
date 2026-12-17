import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/report_status_style.dart';
import 'report_detail_page.dart';

/// Interactive Municipal AI Assistant page matching `design.md` Section 6.2 #11:
/// - AppBar: title "Asisten Kota" + clear history action button
/// - Quick prompt chips both when empty and as a horizontal suggestion bar
/// - Clean chat bubbles: User right (teal `#0F6E6E`, white text), Assistant left (surface, 1px border)
/// - Contextual response generation analyzing specific words & topics sent by user
/// - Displays related active case cards directly inside the chatbot response
/// - Sticky bottom input bar with `resizeToAvoidBottomInset: true`
class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({
    super.key,
    required this.store,
    this.showAppBar = true,
  });

  final CitizenStore store;
  final bool showAppBar;

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  String? _selectedKeyword;
  double? _selectedRangeMeters;
  double? _userLat;
  double? _userLng;

  static const _keywordOptions = [
    'Jalan',
    'Lampu',
    'Sampah',
    'Banjir',
    'Pohon',
    'Trotoar',
  ];

  static const _rangeOptions = <(String, double?)>[
    ('Semua', null),
    ('500 m', 500),
    ('1 km', 1000),
    ('2 km', 2000),
    ('5 km', 5000),
  ];

  static const _quickPrompts = [
    'Cara melaporkan lampu jalan mati',
    'Kategori masalah apa saja?',
    'Alur penanganan laporan',
    'Lapor jalan berlubang',
    'Banjir & drainase tersumbat',
    'Kirim laporan secara anonim',
  ];

  @override
  void initState() {
    super.initState();
    _tryLoadUserLocation();
  }

  Future<void> _tryLoadUserLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _userLat = pos.latitude;
        _userLng = pos.longitude;
      });
    } catch (_) {
      // Gracefully fall back to CitizenStore default city center.
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) {
    final prompt = text.trim();
    if (prompt.isEmpty && _selectedKeyword == null && _selectedRangeMeters == null) {
      return;
    }
    _textController.clear();
    widget.store.sendChatMessage(
      prompt,
      keyword: _selectedKeyword,
      rangeMeters: _selectedRangeMeters,
      centerLat: _userLat,
      centerLng: _userLng,
    );
    _scrollToBottom();
  }

  void _searchWithFilters() {
    final prompt = _textController.text.trim();
    _textController.clear();
    widget.store.sendChatMessage(
      prompt.isEmpty && _selectedKeyword == null && _selectedRangeMeters == null
          ? 'Tampilkan laporan terbaru'
          : prompt,
      keyword: _selectedKeyword,
      rangeMeters: _selectedRangeMeters,
      centerLat: _userLat,
      centerLng: _userLng,
    );
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final messages = widget.store.chatHistory;
        final content = Column(
          children: [
            Expanded(
              child: messages.isEmpty
                  ? _buildEmptyState(c)
                  : _buildChatMessageList(messages, c),
            ),
            _buildBottomInputBar(c),
          ],
        );

        if (!widget.showAppBar) {
          return content;
        }

        return Scaffold(
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            title: const Text('Asisten Kota'),
            actions: [
              if (messages.isNotEmpty)
                IconButton(
                  tooltip: 'Hapus riwayat chat',
                  onPressed: () => _confirmClearHistory(context),
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: messages.isEmpty
                    ? _buildEmptyState(c)
                    : _buildChatMessageList(messages, c),
              ),
              _buildKeywordAndRangeBar(c),
              _buildTopicSuggestionsBar(c),
              _buildBottomInputBar(c),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(KotaKuColors c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        const EmptyStateView(
          icon: Icons.smart_toy_outlined,
          title: 'Tanya Asisten Kota',
          message:
              'Tanyakan seputar panduan pelaporan masalah kota, kategori layanan, '
              'atau alur penanganan laporan.',
        ),
        const SizedBox(height: 16),
        Text(
          'Topik Pertanyaan Cepat',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickPrompts.map((prompt) {
            return ActionChip(
              label: Text(prompt),
              backgroundColor: c.surfaceSubtle,
              side: BorderSide(color: c.border, width: 1),
              labelStyle: TextStyle(
                color: c.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              onPressed: () => _sendMessage(prompt),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildChatMessageList(List<ChatMessage> messages, KotaKuColors c) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        return _ChatBubbleTile(
          message: message,
          store: widget.store,
        );
      },
    );
  }

  Widget _buildKeywordAndRangeBar(KotaKuColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _keywordOptions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final kw = _keywordOptions[index];
                final isSelected = _selectedKeyword == kw;
                return ChoiceChip(
                  key: ValueKey('assistant-keyword-$kw'),
                  label: Text(kw),
                  selected: isSelected,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  labelStyle: TextStyle(
                    color: isSelected ? c.onPrimary : c.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  selectedColor: c.primary,
                  backgroundColor: c.surfaceSubtle,
                  side: BorderSide(
                    color: isSelected ? c.primary : c.border,
                    width: 1,
                  ),
                  onSelected: (selected) {
                    setState(() {
                      _selectedKeyword = selected ? kw : null;
                    });
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _rangeOptions.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final (label, meters) = _rangeOptions[index];
                      final isSelected = _selectedRangeMeters == meters;
                      return ChoiceChip(
                        key: ValueKey('assistant-range-$label'),
                        label: Text(label),
                        selected: isSelected,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        labelStyle: TextStyle(
                          color: isSelected ? c.primary : c.textSecondary,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        ),
                        selectedColor: c.primarySoft,
                        backgroundColor: c.surfaceSubtle,
                        side: BorderSide(
                          color: isSelected ? c.primary : c.border,
                          width: 1,
                        ),
                        onSelected: (_) {
                          setState(() {
                            _selectedRangeMeters = meters;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 32,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('assistant-search-reports-button'),
                  onPressed: _searchWithFilters,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.search_rounded, size: 16),
                  label: const Text('Cari', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopicSuggestionsBar(KotaKuColors c) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        scrollDirection: Axis.horizontal,
        itemCount: _quickPrompts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final prompt = _quickPrompts[index];
          return ActionChip(
            label: Text(prompt),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            backgroundColor: c.surfaceSubtle,
            side: BorderSide(color: c.border, width: 1),
            labelStyle: TextStyle(
              color: c.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            onPressed: () => _sendMessage(prompt),
          );
        },
      ),
    );
  }

  Widget _buildBottomInputBar(KotaKuColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Tanya Asisten Kota...',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onSubmitted: _sendMessage,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              width: 48,
              child: IconButton.filled(
                tooltip: 'Kirim pesan',
                style: IconButton.styleFrom(
                  backgroundColor: c.primary,
                  foregroundColor: c.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      KotaKuLayout.radiusButton,
                    ),
                  ),
                ),
                onPressed: () => _sendMessage(_textController.text),
                icon: const Icon(Icons.send_rounded, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus riwayat chat?'),
        content: const Text('Percakapan dengan Asisten Kota akan dibersihkan.'),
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

    if (confirmed == true) {
      widget.store.clearChatHistory();
    }
  }
}

class _ChatBubbleTile extends StatelessWidget {
  const _ChatBubbleTile({
    required this.message,
    required this.store,
  });

  final ChatMessage message;
  final CitizenStore store;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isUser = message.isUser;
    final relatedReports = message.relatedReportIds
        .map((id) => store.reportById(id))
        .whereType<CityReport>()
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser) ...[
                CircleAvatar(
                  radius: 16,
                  backgroundColor: c.primarySoft,
                  child: Icon(
                    Icons.smart_toy_outlined,
                    size: 18,
                    color: c.primary,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? c.primary : c.surface,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(KotaKuLayout.radiusCard),
                      topRight: const Radius.circular(KotaKuLayout.radiusCard),
                      bottomLeft: Radius.circular(
                        isUser ? KotaKuLayout.radiusCard : 2,
                      ),
                      bottomRight: Radius.circular(
                        isUser ? 2 : KotaKuLayout.radiusCard,
                      ),
                    ),
                    border: isUser ? null : Border.all(color: c.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FormattedChatMessage(
                        text: message.text,
                        isUser: isUser,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatTime(message.timestamp),
                        style: TextStyle(
                          color: isUser
                              ? c.onPrimary.withValues(alpha: 0.75)
                              : c.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (isUser) const SizedBox(width: 24),
            ],
          ),

          // Render interactive related report cards below AI response
          if (!isUser && relatedReports.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final report in relatedReports)
                    _RelatedReportCard(
                      report: report,
                      distanceMeters: message.reportDistancesMeters[report.id],
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReportDetailPage(
                            store: store,
                            reportId: report.id,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _RelatedReportCard extends StatelessWidget {
  const _RelatedReportCard({
    required this.report,
    required this.onTap,
    this.distanceMeters,
  });

  final CityReport report;
  final VoidCallback onTap;
  final double? distanceMeters;

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    final km = meters / 1000;
    return km == km.roundToDouble()
        ? '${km.toInt()} km'
        : '${km.toStringAsFixed(1)} km';
  }

  String _formatRelativeAge(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes.clamp(1, 59);
      return '$mins mnt lalu';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} jam lalu';
    }
    return '${diff.inDays} hari lalu';
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final metaParts = <String>[
      report.address,
      if (distanceMeters != null) _formatDistance(distanceMeters!),
      _formatRelativeAge(report.createdAt),
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        side: BorderSide(color: c.primary.withValues(alpha: 0.3), width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(
                reportCategoryIcon(report.category),
                color: c.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      metaParts.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              StatusBadge(status: report.status),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 18, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormattedChatMessage extends StatelessWidget {
  const _FormattedChatMessage({
    required this.text,
    required this.isUser,
  });

  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final baseStyle = TextStyle(
      color: isUser ? c.onPrimary : c.textPrimary,
      fontSize: 14,
      height: 1.45,
    );

    final pattern = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*');
    final matches = pattern.allMatches(text);
    if (matches.isEmpty) {
      return Text(text, style: baseStyle);
    }

    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(
            text: text.substring(cursor, match.start),
            style: baseStyle,
          ),
        );
      }
      final boldText = match.group(1);
      final italicText = match.group(2);
      if (boldText != null) {
        spans.add(
          TextSpan(
            text: boldText,
            style: baseStyle.copyWith(fontWeight: FontWeight.bold),
          ),
        );
      } else if (italicText != null) {
        spans.add(
          TextSpan(
            text: italicText,
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
    }

    return Text.rich(TextSpan(children: spans));
  }
}
