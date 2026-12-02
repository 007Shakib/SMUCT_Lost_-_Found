import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../services/notification_service.dart';
import '../../widgets/empty_state.dart';

/// Notifications Inbox Screen backed by Supabase Realtime stream
class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = NotificationService();

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: service.watch(),
      builder: (context, snapshot) {
        final notifications = snapshot.data ?? [];
        final hasUnread = notifications.any((n) => n['is_read'] != true);

        return Scaffold(
          backgroundColor: AppTheme.lightBackground,
          appBar: AppBar(
            title: const Text('Notifications'),
            backgroundColor: Colors.white,
            foregroundColor: AppTheme.textMain,
            elevation: 0.5,
            actions: [
              if (hasUnread)
                TextButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await service.markAllAsRead();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('All notifications marked as read'),
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Could not mark notifications as read'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                    }
                  },
                  child: const Text(
                    'Mark all read',
                    style: TextStyle(color: AppTheme.accentCyan, fontSize: 12),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: snapshot.connectionState == ConnectionState.waiting &&
                    notifications.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : snapshot.hasError
                    ? const EmptyState(
                        icon: Icons.error_outline_rounded,
                        title: 'Could Not Load Notifications',
                        description:
                            'Please check your connection and try again.',
                      )
                    : notifications.isEmpty
                        ? const EmptyState(
                            icon: Icons.notifications_off_outlined,
                            title: "You're all caught up",
                            description:
                                'There are no new notifications or updates at this time.',
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: notifications.length,
                            itemBuilder: (ctx, idx) {
                              final notif = notifications[idx];
                              final id = notif['id'].toString();
                              final title =
                                  (notif['title'] as String?) ?? 'Notification';
                              final body = (notif['body'] as String?) ?? '';
                              final isRead = notif['is_read'] == true;
                              final createdRaw = notif['created_at'] as String?;
                              final createdAt = createdRaw != null
                                  ? DateTime.tryParse(createdRaw)?.toLocal()
                                  : null;
                              final formattedDate = createdAt != null
                                  ? DateFormat('MMM d, h:mm a')
                                      .format(createdAt)
                                  : '';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: isRead
                                      ? Colors.white
                                      : AppTheme.accentCyan
                                          .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isRead
                                        ? AppTheme.borderSubtle
                                        : AppTheme.accentCyan
                                            .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(14),
                                  leading: CircleAvatar(
                                    backgroundColor: isRead
                                        ? const Color(0xFFF1F5F9)
                                        : AppTheme.accentCyan
                                            .withValues(alpha: 0.2),
                                    child: Icon(
                                      title.toLowerCase().contains('approved')
                                          ? Icons.check_circle_outline_rounded
                                          : (title
                                                  .toLowerCase()
                                                  .contains('rejected')
                                              ? Icons.cancel_outlined
                                              : Icons
                                                  .notifications_active_outlined),
                                      color: isRead
                                          ? AppTheme.textMuted
                                          : AppTheme.accentCyan,
                                      size: 20,
                                    ),
                                  ),
                                  title: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: TextStyle(
                                            color: AppTheme.textMain,
                                            fontSize: 14,
                                            fontWeight: isRead
                                                ? FontWeight.w600
                                                : FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (formattedDate.isNotEmpty)
                                        Text(
                                          formattedDate,
                                          style: const TextStyle(
                                            color: Color(0xFF64748B),
                                            fontSize: 10,
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      body,
                                      style: TextStyle(
                                        color: isRead
                                            ? AppTheme.textMuted
                                            : const Color(0xFF334155),
                                        fontSize: 12,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                  onTap: isRead
                                      ? null
                                      : () => service.markAsRead(id),
                                ),
                              );
                            },
                          ),
          ),
        );
      },
    );
  }
}
