import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:secret_santa/features/notifications/domain/usecases/get_notifications_stream.dart';
import 'package:secret_santa/features/notifications/domain/usecases/mark_notification_as_read.dart';
import 'package:secret_santa/features/notifications/domain/usecases/mark_all_notifications_as_read.dart';
import 'package:secret_santa/features/notifications/presentation/bloc/notification_event.dart';
import 'package:secret_santa/features/notifications/presentation/bloc/notification_state.dart';

class NotificationBloc extends Bloc<NotificationEvent, NotificationState> {
  final GetNotificationsStream _getNotificationsStream;
  final MarkNotificationAsRead _markNotificationAsRead;
  final MarkAllNotificationsAsRead _markAllNotificationsAsRead;

  NotificationBloc({
    required GetNotificationsStream getNotificationsStream,
    required MarkNotificationAsRead markNotificationAsRead,
    required MarkAllNotificationsAsRead markAllNotificationsAsRead,
  })  : _getNotificationsStream = getNotificationsStream,
        _markNotificationAsRead = markNotificationAsRead,
        _markAllNotificationsAsRead = markAllNotificationsAsRead,
        super(const NotificationState()) {
    on<LoadNotificationsEvent>(_onLoadNotifications);
    on<MarkNotificationAsReadEvent>(_onMarkAsRead);
    on<MarkAllNotificationsAsReadEvent>(_onMarkAllAsRead);
  }

  Future<void> _onLoadNotifications(
    LoadNotificationsEvent event,
    Emitter<NotificationState> emit,
  ) async {
    emit(state.copyWith(status: NotificationStatus.loading));

    await emit.forEach(
      _getNotificationsStream(),
      onData: (notifications) {
        final unreadCount =
            notifications.where((n) => !n.isRead).length;
        return state.copyWith(
          status: NotificationStatus.loaded,
          notifications: notifications,
          unreadCount: unreadCount,
        );
      },
      onError: (error, stackTrace) {
        return state.copyWith(
          status: NotificationStatus.error,
          errorMessage: error.toString(),
        );
      },
    );
  }

  Future<void> _onMarkAsRead(
    MarkNotificationAsReadEvent event,
    Emitter<NotificationState> emit,
  ) async {
    await _markNotificationAsRead(event.notificationId);
    // Stream will auto-update the state
  }

  Future<void> _onMarkAllAsRead(
    MarkAllNotificationsAsReadEvent event,
    Emitter<NotificationState> emit,
  ) async {
    await _markAllNotificationsAsRead();
    // Stream will auto-update the state
  }
}
