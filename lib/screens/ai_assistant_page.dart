import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';

/// Interactive Municipal AI Assistant page matching `design.md` Section 6.2 #11:
/// - AppBar: title "Asisten Kota" + clear history action button
/// - Quick prompt chips when empty:
///   "Cara melaporkan lampu jalan mati", "Kategori masalah apa saja?", "Alur penanganan laporan"
/// - Clean chat bubbles: User right (teal `#0F6E6E`, white text), Assistant left (surface, 1px border)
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

  static const _quickPrompts = [
    'Cara melaporkan lampu jalan mati',
    'Kategori masalah apa saja?',
    'Alur penanganan laporan',
  ];

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) {
    final prompt = text.trim();
    if (prompt.isEmpty) return;
    _textController.clear();
    widget.store.sendChatMessage(prompt);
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
          body: content,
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
          'Pertanyaan Cepat',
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
        return _ChatBubbleTile(message: message);
      },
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
  const _ChatBubbleTile({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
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
                  Text(
                    message.text,
                    style: TextStyle(
                      color: isUser ? c.onPrimary : c.textPrimary,
                      fontSize: 14,
                      height: 1.45,
                    ),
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
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
