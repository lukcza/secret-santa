import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:secret_santa/core/extensions/context_extension.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';
import 'package:secret_santa/features/notifications/presentation/bloc/notification_bloc.dart';
import 'package:secret_santa/features/notifications/presentation/bloc/notification_event.dart';
import 'package:secret_santa/features/notifications/presentation/bloc/notification_state.dart';
import 'package:secret_santa/features/notifications/presentation/widgets/notification_tile.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A150E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A150E),
        elevation: 0,
        title: Text(
          context.loc.notificationsTitle,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
          ),
        ),
        leading: IconButton(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
        ),
        actions: [
          BlocBuilder<NotificationBloc, NotificationState>(
            builder: (context, state) {
              if (state.unreadCount == 0) return const SizedBox.shrink();
              return IconButton(
                onPressed: () {
                  context
                      .read<NotificationBloc>()
                      .add(const MarkAllNotificationsAsReadEvent());
                },
                icon: const Icon(
                  Icons.done_all_rounded,
                  color: Color(0xFFFFC107),
                ),
                tooltip: context.loc.markAllAsRead,
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationBloc, NotificationState>(
        builder: (context, state) {
          if (state.status == NotificationStatus.loading) {
            return const Center(
              child: CircularProgressIndicator(
                color: Color(0xFFD32F2F),
              ),
            );
          }

          if (state.notifications.isEmpty) {
            return _buildEmptyState(context);
          }

          final grouped = _groupByDate(state.notifications);

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 100),
            itemCount: grouped.length,
            itemBuilder: (context, index) {
              final section = grouped[index];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Section header
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Text(
                      section.title,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  // Notification tiles
                  ...section.notifications.map(
                    (notification) => NotificationTile(
                      notification: notification,
                      onTap: () {
                        // Mark as read on tap
                        if (!notification.isRead) {
                          context.read<NotificationBloc>().add(
                                MarkNotificationAsReadEvent(
                                  notificationId: notification.id,
                                ),
                              );
                        }
                        // Navigate to the group
                        context.go('/group/${notification.groupId}');
                      },
                      onDismiss: () {
                        context.read<NotificationBloc>().add(
                              MarkNotificationAsReadEvent(
                                notificationId: notification.id,
                              ),
                            );
                      },
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFF112217),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF2E7D32).withOpacity(0.3),
              ),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 36,
              color: Color(0xFFA1B0A6),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.loc.noNotifications,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.loc.noNotificationsSub,
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  List<_NotificationSection> _groupByDate(
    List<NotificationEntity> notifications,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final todayList = <NotificationEntity>[];
    final yesterdayList = <NotificationEntity>[];
    final olderList = <NotificationEntity>[];

    for (final n in notifications) {
      final nDate = DateTime(n.createdAt.year, n.createdAt.month, n.createdAt.day);
      if (nDate == today) {
        todayList.add(n);
      } else if (nDate == yesterday) {
        yesterdayList.add(n);
      } else {
        olderList.add(n);
      }
    }

    final sections = <_NotificationSection>[];
    if (todayList.isNotEmpty) {
      sections.add(_NotificationSection(title: 'TODAY', notifications: todayList));
    }
    if (yesterdayList.isNotEmpty) {
      sections.add(
        _NotificationSection(title: 'YESTERDAY', notifications: yesterdayList),
      );
    }
    if (olderList.isNotEmpty) {
      sections.add(
        _NotificationSection(title: 'OLDER', notifications: olderList),
      );
    }

    return sections;
  }
}

class _NotificationSection {
  final String title;
  final List<NotificationEntity> notifications;

  _NotificationSection({required this.title, required this.notifications});
}
