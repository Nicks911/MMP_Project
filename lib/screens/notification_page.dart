import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import 'report_detail_page.dart';

/// Notification page matching `design.md` Section 6.1 #3:
/// - AppBar: title "Notifikasi" + text button "Tandai semua dibaca"
/// - Vertical list with 1 px dividers
/// - Unread items have a teal 8 dp dot on the left & `#E6F4F4` subtle background
/// - Icon type, 2-line text, timestamp
/// - Tapping directly opens ReportDetailPage (passing role context for Operator)
class NotificationPage extends StatelessWidget {
  const NotificationPage({
    super.key,
    required this.store,
    this.currentUser,
    this.authStore,
  });

  final CitizenStore store;
  final AppUser? currentUser;
  final AuthStore? authStore;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final role = currentUser?.role;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final notifications = store.notificationsForRole(role);
        final unreadCount = store.unreadNotificationCountForRole(role);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifikasi'),
            actions: [
              if (unreadCount > 0)
                TextButton(
                  key: const ValueKey('notifications-mark-all-read'),
                  onPressed: () => store.markAllNotificationsAsRead(role: role),
                  child: const Text('Tandai semua dibaca'),
                ),
            ],
          ),
          body: notifications.isEmpty
              ? const EmptyStateView(
                  icon: Icons.notifications_none_rounded,
                  title: 'Belum ada notifikasi',
                  message:
                      'Pembaruan status laporan, penugasan, bukti lapangan, dan moderasi akan tampil di sini.',
                )
              : ListView.separated(
                  itemCount: notifications.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
                  itemBuilder: (context, index) {
                    final item = notifications[index];
                    return _NotificationTile(
                      notification: item,
                      onTap: () {
                        store.markNotificationAsRead(item.id);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReportDetailPage(
                              store: store,
                              reportId: item.reportId,
                              currentUser: currentUser,
                              availableOfficers:
                                  authStore?.activeOfficers ?? const [],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isUnread = !notification.isRead;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: isUnread ? c.primarySoft.withValues(alpha: 0.5) : c.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isUnread) ...[
              Container(
                margin: const EdgeInsets.only(top: 6),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: c.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
            ] else
              const SizedBox(width: 16),
            CircleAvatar(
              radius: 18,
              backgroundColor: isUnread ? c.primarySoft : c.surfaceSubtle,
              child: Icon(
                _iconForType(notification.iconType),
                size: 20,
                color: isUnread ? c.primary : c.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _timeAgo(notification.timestamp),
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'comment' => Icons.chat_bubble_outline_rounded,
      'assignment' => Icons.engineering_rounded,
      'revision' => Icons.rate_review_outlined,
      'verification' => Icons.check_circle_outline_rounded,
      'moderation' => Icons.shield_outlined,
      _ => Icons.notifications_none_rounded,
    };
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }
}
