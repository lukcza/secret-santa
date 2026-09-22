import 'package:flutter/material.dart';
import 'package:secret_santa/core/enums/notification_type.dart';
import 'package:secret_santa/core/extensions/context_extension.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';

class NotificationTile extends StatelessWidget {
  final NotificationEntity notification;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isUnread = !notification.isRead;

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismiss(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF2E7D32).withOpacity(0.3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.done_all_rounded,
          color: Color(0xFF66BB6A),
        ),
      ),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isUnread
                ? const Color(0xFF1A2E1F)
                : const Color(0xFF112217).withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
            border: isUnread
                ? Border.all(
                    color: const Color(0xFF2E7D32).withOpacity(0.4),
                    width: 1,
                  )
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _iconBackgroundColor(notification.type),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _icon(notification.type),
                  color: _iconColor(notification.type),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _buildTitle(context, notification),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight:
                            isUnread ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _buildBody(context, notification),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _formatTime(notification.createdAt),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.35),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              // Unread indicator
              if (isUnread)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6, left: 8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFC107),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _buildTitle(BuildContext context, NotificationEntity n) {
    final loc = context.loc;
    switch (n.type) {
      case NotificationType.groupStatusChanged:
        return loc.notifGroupStatusTitle;
      case NotificationType.memberJoined:
        return loc.notifMemberJoinedTitle;
      case NotificationType.groupInvitation:
        return loc.notifGroupInvitationTitle;
      case NotificationType.drawCompleted:
        return loc.notifDrawCompletedTitle;
      case NotificationType.wishlistUpdated:
        return loc.notifWishlistUpdatedTitle;
      case NotificationType.eventReminderWeek:
        return loc.notifEventReminderTitle;
      case NotificationType.eventReminderDay:
        return loc.notifEventReminderTitle;
    }
  }

  String _buildBody(BuildContext context, NotificationEntity n) {
    final loc = context.loc;
    final groupTitle = n.groupTitle;
    switch (n.type) {
      case NotificationType.groupStatusChanged:
        final newStatus = n.data?['newStatus'] ?? '';
        return loc.notifGroupStatusBody(groupTitle, newStatus);
      case NotificationType.memberJoined:
        final memberName = n.senderName ?? '';
        return loc.notifMemberJoinedBody(memberName, groupTitle);
      case NotificationType.groupInvitation:
        return loc.notifGroupInvitationBody(groupTitle);
      case NotificationType.drawCompleted:
        return loc.notifDrawCompletedBody(groupTitle);
      case NotificationType.wishlistUpdated:
        return loc.notifWishlistUpdatedBody(groupTitle);
      case NotificationType.eventReminderWeek:
        return loc.notifEventReminderWeekBody(groupTitle);
      case NotificationType.eventReminderDay:
        return loc.notifEventReminderDayBody(groupTitle);
    }
  }

  IconData _icon(NotificationType type) {
    switch (type) {
      case NotificationType.groupStatusChanged:
        return Icons.swap_horiz_rounded;
      case NotificationType.memberJoined:
        return Icons.person_add_rounded;
      case NotificationType.groupInvitation:
        return Icons.mail_rounded;
      case NotificationType.drawCompleted:
        return Icons.celebration_rounded;
      case NotificationType.wishlistUpdated:
        return Icons.card_giftcard_rounded;
      case NotificationType.eventReminderWeek:
        return Icons.event_rounded;
      case NotificationType.eventReminderDay:
        return Icons.alarm_rounded;
    }
  }

  Color _iconColor(NotificationType type) {
    switch (type) {
      case NotificationType.groupStatusChanged:
        return const Color(0xFF42A5F5);
      case NotificationType.memberJoined:
        return const Color(0xFF66BB6A);
      case NotificationType.groupInvitation:
        return const Color(0xFFFFC107);
      case NotificationType.drawCompleted:
        return const Color(0xFFEF5350);
      case NotificationType.wishlistUpdated:
        return const Color(0xFFAB47BC);
      case NotificationType.eventReminderWeek:
        return const Color(0xFFFF9800);
      case NotificationType.eventReminderDay:
        return const Color(0xFFFF5722);
    }
  }

  Color _iconBackgroundColor(NotificationType type) {
    return _iconColor(type).withOpacity(0.15);
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }
}
