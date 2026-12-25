import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import '../services/kotaku_chat_prompt.dart';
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
  int _lastMessageCount = 0;
  bool _lastIsChatLoading = false;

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
    _lastMessageCount = widget.store.chatHistory.length;
    _lastIsChatLoading = widget.store.isChatLoading;
    widget.store.addListener(_handleStoreChanged);
    _tryLoadUserLocation();
  }

  @override
  void didUpdateWidget(covariant AiAssistantPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_handleStoreChanged);
      _lastMessageCount = widget.store.chatHistory.length;
      _lastIsChatLoading = widget.store.isChatLoading;
      widget.store.addListener(_handleStoreChanged);
    }
  }

  void _handleStoreChanged() {
    final messageCount = widget.store.chatHistory.length;
    final isLoading = widget.store.isChatLoading;
    final shouldScroll =
        messageCount > _lastMessageCount || isLoading != _lastIsChatLoading;
    _lastMessageCount = messageCount;
    _lastIsChatLoading = isLoading;
    if (shouldScroll) {
      _scrollToBottom();
    }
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
    widget.store.removeListener(_handleStoreChanged);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) {
    if (widget.store.isChatLoading) return;
    final prompt = text.trim();
    if (prompt.isEmpty &&
        _selectedKeyword == null &&
        _selectedRangeMeters == null) {
      return;
    }
    _textController.clear();
    unawaited(
      widget.store.sendChatMessage(
        prompt,
        keyword: _selectedKeyword,
        rangeMeters: _selectedRangeMeters,
        centerLat: _userLat,
        centerLng: _userLng,
      ),
    );
    _scrollToBottom();
  }

  void _searchWithFilters() {
    if (widget.store.isChatLoading) return;
    final prompt = _textController.text.trim();
    _textController.clear();
    unawaited(
      widget.store.sendChatMessage(
        prompt.isEmpty &&
                _selectedKeyword == null &&
                _selectedRangeMeters == null
            ? 'Tampilkan laporan terbaru'
            : prompt,
        keyword: _selectedKeyword,
        rangeMeters: _selectedRangeMeters,
        centerLat: _userLat,
        centerLng: _userLng,
      ),
    );
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final messages = widget.store.chatHistory;
        final isLoading = widget.store.isChatLoading;
        final chatNotice = widget.store.chatNotice;
        final showMessageList = messages.isNotEmpty || isLoading;

        Widget buildBody({required bool includeFilters}) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
              final isWide = maxWidth >= 720;
              final showSideFraming = maxWidth > KotaKuLayout.chatMaxWidth + 24;
              final maxAccessoryHeight = constraints.hasBoundedHeight
                  ? (constraints.maxHeight * 0.42).clamp(0.0, double.infinity)
                  : double.infinity;
              final chatColumn = Column(
                children: [
                  Expanded(
                    child: showMessageList
                        ? _buildChatMessageList(
                            messages,
                            c,
                            isLoading: isLoading,
                            isWide: isWide,
                          )
                        : _buildEmptyState(c),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxAccessoryHeight),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (chatNotice != null)
                            _buildChatNoticeBar(chatNotice, c, isWide: isWide),
                          if (includeFilters)
                            _buildKeywordAndRangeBar(
                              c,
                              isLoading: isLoading,
                              isWide: isWide,
                            ),
                          _buildTopicSuggestionsBar(
                            c,
                            isLoading: isLoading,
                            isWide: isWide,
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildBottomInputBar(c, isLoading: isLoading, isWide: isWide),
                ],
              );

              if (!isWide) {
                return chatColumn;
              }

              return Center(
                child: Container(
                  constraints: const BoxConstraints(
                    maxWidth: KotaKuLayout.chatMaxWidth,
                  ),
                  decoration: showSideFraming
                      ? BoxDecoration(
                          color: c.background,
                          border: Border.symmetric(
                            vertical: BorderSide(color: c.border, width: 1),
                          ),
                        )
                      : null,
                  child: chatColumn,
                ),
              );
            },
          );
        }

        if (!widget.showAppBar) {
          return buildBody(includeFilters: false);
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
          body: buildBody(includeFilters: true),
        );
      },
    );
  }

  Widget _buildEmptyState(KotaKuColors c) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: const EmptyStateView(
            icon: Icons.smart_toy_outlined,
            title: 'Tanya Asisten Kota',
            message:
                'Tanyakan seputar panduan pelaporan masalah kota, kategori layanan, '
                'atau alur penanganan laporan.',
          ),
        ),
      ),
    );
  }

  Widget _buildChatMessageList(
    List<ChatMessage> messages,
    KotaKuColors c, {
    required bool isLoading,
    bool isWide = false,
  }) {
    final horizontal = isWide ? 24.0 : 16.0;
    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 16),
      itemCount: messages.length + (isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= messages.length) {
          return const _TypingIndicatorBubble(
            key: ValueKey('assistant-loading-bubble'),
          );
        }
        final message = messages[index];
        return _ChatBubbleTile(
          message: message,
          store: widget.store,
        );
      },
    );
  }

  Widget _buildChatNoticeBar(
    String notice,
    KotaKuColors c, {
    bool isWide = false,
  }) {
    return Container(
      key: const ValueKey('assistant-notice-bar'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.warningBg,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 20 : 14,
        vertical: 8,
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: c.warningFg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              notice,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.warningFg,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeywordAndRangeBar(
    KotaKuColors c, {
    required bool isLoading,
    bool isWide = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(
        isWide ? 20 : 12,
        8,
        isWide ? 20 : 12,
        8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var index = 0; index < _keywordOptions.length; index++) ...[
                  if (index > 0) const SizedBox(width: 6),
                  ChoiceChip(
                    key: ValueKey('assistant-keyword-${_keywordOptions[index]}'),
                    label: Text(_keywordOptions[index]),
                    selected: _selectedKeyword == _keywordOptions[index],
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    labelStyle: TextStyle(
                      color: _selectedKeyword == _keywordOptions[index]
                          ? c.onPrimary
                          : c.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    selectedColor: c.primary,
                    backgroundColor: c.surfaceSubtle,
                    side: BorderSide(
                      color: _selectedKeyword == _keywordOptions[index]
                          ? c.primary
                          : c.border,
                      width: 1,
                    ),
                    onSelected: (selected) {
                      setState(() {
                        _selectedKeyword =
                            selected ? _keywordOptions[index] : null;
                      });
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var index = 0;
                          index < _rangeOptions.length;
                          index++) ...[
                        if (index > 0) const SizedBox(width: 6),
                        ChoiceChip(
                          key: ValueKey(
                            'assistant-range-${_rangeOptions[index].$1}',
                          ),
                          label: Text(_rangeOptions[index].$1),
                          selected:
                              _selectedRangeMeters == _rangeOptions[index].$2,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          labelStyle: TextStyle(
                            color: _selectedRangeMeters ==
                                    _rangeOptions[index].$2
                                ? c.primary
                                : c.textSecondary,
                            fontSize: 12,
                            fontWeight: _selectedRangeMeters ==
                                    _rangeOptions[index].$2
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                          selectedColor: c.primarySoft,
                          backgroundColor: c.surfaceSubtle,
                          side: BorderSide(
                            color: _selectedRangeMeters ==
                                    _rangeOptions[index].$2
                                ? c.primary
                                : c.border,
                            width: 1,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedRangeMeters = _rangeOptions[index].$2;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                key: const ValueKey('assistant-search-reports-button'),
                onPressed: isLoading ? null : _searchWithFilters,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.search_rounded, size: 16),
                label: const Text('Cari', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopicSuggestionsBar(
    KotaKuColors c, {
    required bool isLoading,
    bool isWide = false,
  }) {
    final horizontal = isWide ? 20.0 : 16.0;
    return Container(
      key: const ValueKey('assistant-quick-prompts-bar'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: Text(
              'Topik Pertanyaan Cepat',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _quickPrompts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ActionChip(
                    label: Text(_quickPrompts[i]),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: c.surfaceSubtle,
                    side: BorderSide(color: c.border, width: 1),
                    labelStyle: TextStyle(
                      color: isLoading ? c.textMuted : c.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    onPressed: isLoading
                        ? null
                        : () => _sendMessage(_quickPrompts[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomInputBar(
    KotaKuColors c, {
    required bool isLoading,
    bool isWide = false,
  }) {
    final horizontal = isWide ? 20.0 : 16.0;
    return Container(
      key: const ValueKey('assistant-input-bar'),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 10),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 3,
                maxLength: KotaKuChatPrompt.maxUserPromptLength,
                buildCounter: (
                  context, {
                  required currentLength,
                  required isFocused,
                  required maxLength,
                }) {
                  if (currentLength <= 400 || maxLength == null) {
                    return null;
                  }
                  return Text(
                    '$currentLength/$maxLength',
                    style: TextStyle(
                      color:
                          currentLength >= maxLength ? c.danger : c.textMuted,
                      fontSize: 11,
                    ),
                  );
                },
                decoration: const InputDecoration(
                  hintText: 'Tanya Asisten Kota...',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onSubmitted: isLoading ? null : _sendMessage,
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
                onPressed:
                    isLoading ? null : () => _sendMessage(_textController.text),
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

class _TypingIndicatorBubble extends StatelessWidget {
  const _TypingIndicatorBubble({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(KotaKuLayout.radiusCard),
                    topRight: Radius.circular(KotaKuLayout.radiusCard),
                    bottomLeft: Radius.circular(2),
                    bottomRight: Radius.circular(KotaKuLayout.radiusCard),
                  ),
                  border: Border.all(color: c.border, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Asisten Kota sedang menyusun jawaban...',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isUser ? c.primary : c.surface,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(KotaKuLayout.radiusCard),
                        topRight: const Radius.circular(
                          KotaKuLayout.radiusCard,
                        ),
                        bottomLeft: Radius.circular(
                          isUser ? KotaKuLayout.radiusCard : 2,
                        ),
                        bottomRight: Radius.circular(
                          isUser ? 2 : KotaKuLayout.radiusCard,
                        ),
                      ),
                      border: isUser
                          ? null
                          : Border.all(color: c.border, width: 1),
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
              ),
              if (isUser) const SizedBox(width: 24),
            ],
          ),

          // Render interactive related report cards below AI response
          if (!isUser && relatedReports.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final report in relatedReports)
                      _RelatedReportCard(
                        report: report,
                        distanceMeters:
                            message.reportDistancesMeters[report.id],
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaParts.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 6),
                    StatusBadge(status: report.status),
                  ],
                ),
              ),
              const SizedBox(width: 4),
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
