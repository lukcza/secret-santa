import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:secret_santa/features/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:secret_santa/features/notifications/data/models/notification_model.dart';

class NotificationRemoteDataSourceImpl implements NotificationRemoteDataSource {
  final FirebaseFirestore _firestore;

  NotificationRemoteDataSourceImpl(this._firestore);

  CollectionReference<Map<String, dynamic>> get _notificationsCol =>
      _firestore.collection('notifications');

  @override
  Stream<List<NotificationModel>> getNotificationsStream(String uid) {
    return _notificationsCol
        .where('recipientUID', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => NotificationModel.fromSnapshot(doc))
              .toList(),
        );
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    await _notificationsCol.doc(notificationId).update({'isRead': true});
  }

  @override
  Future<void> markAllAsRead(String uid) async {
    final batch = _firestore.batch();
    final unreadDocs = await _notificationsCol
        .where('recipientUID', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();

    for (final doc in unreadDocs.docs) {
      batch.update(doc.reference, {'isRead': true});
    }

    await batch.commit();
  }

  @override
  Future<void> createNotification(NotificationModel notification) async {
    await _notificationsCol.add(notification.toDocument());
  }

  @override
  Future<void> deleteNotification(String notificationId) async {
    await _notificationsCol.doc(notificationId).delete();
  }

  @override
  Future<int> getUnreadCount(String uid) async {
    final snapshot = await _notificationsCol
        .where('recipientUID', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .count()
        .get();

    return snapshot.count ?? 0;
  }
}
