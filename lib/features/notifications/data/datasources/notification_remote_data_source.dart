import 'package:secret_santa/features/notifications/data/models/notification_model.dart';

abstract class NotificationRemoteDataSource {
  /// Returns a real-time stream of notifications for the given user,
  /// ordered by creation date descending.
  Stream<List<NotificationModel>> getNotificationsStream(String uid);

  /// Marks a single notification as read.
  Future<void> markAsRead(String notificationId);

  /// Marks all notifications for the given user as read.
  Future<void> markAllAsRead(String uid);

  /// Creates a new notification document in Firestore.
  Future<void> createNotification(NotificationModel notification);

  /// Deletes a notification document.
  Future<void> deleteNotification(String notificationId);

  /// Returns the count of unread notifications for the given user.
  Future<int> getUnreadCount(String uid);
}
