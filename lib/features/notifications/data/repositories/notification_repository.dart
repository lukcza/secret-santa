import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';

abstract class NotificationRepository {
  /// Stream of notifications for the current user.
  Stream<List<NotificationEntity>> getNotificationsStream();

  /// Mark a single notification as read.
  Future<Either<Failure, void>> markAsRead(String notificationId);

  /// Mark all notifications for the current user as read.
  Future<Either<Failure, void>> markAllAsRead();

  /// Create a notification for a specific recipient.
  Future<Either<Failure, void>> createNotification(
    NotificationEntity notification,
  );

  /// Delete a notification.
  Future<Either<Failure, void>> deleteNotification(String notificationId);

  /// Get the count of unread notifications.
  Future<Either<Failure, int>> getUnreadCount();
}
