import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:secret_santa/core/enums/notification_type.dart';
import 'package:secret_santa/features/notifications/domain/entities/notification_entity.dart';

class NotificationModel extends NotificationEntity {
  const NotificationModel({
    required super.id,
    required super.recipientUID,
    required super.type,
    required super.groupId,
    required super.groupTitle,
    super.senderUID,
    super.senderName,
    super.data,
    required super.isRead,
    required super.createdAt,
  });

  factory NotificationModel.fromEntity(NotificationEntity entity) {
    return NotificationModel(
      id: entity.id,
      recipientUID: entity.recipientUID,
      type: entity.type,
      groupId: entity.groupId,
      groupTitle: entity.groupTitle,
      senderUID: entity.senderUID,
      senderName: entity.senderName,
      data: entity.data,
      isRead: entity.isRead,
      createdAt: entity.createdAt,
    );
  }

  factory NotificationModel.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      id: doc.id,
      recipientUID: data['recipientUID'] ?? '',
      type: _stringToType(data['type']),
      groupId: data['groupId'] ?? '',
      groupTitle: data['groupTitle'] ?? '',
      senderUID: data['senderUID'],
      senderName: data['senderName'],
      data: data['data'] != null
          ? Map<String, dynamic>.from(data['data'] as Map)
          : null,
      isRead: data['isRead'] ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toDocument() {
    return {
      'recipientUID': recipientUID,
      'type': type.name,
      'groupId': groupId,
      'groupTitle': groupTitle,
      'senderUID': senderUID,
      'senderName': senderName,
      'data': data,
      'isRead': isRead,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  static NotificationType _stringToType(String? typeStr) {
    return NotificationType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => NotificationType.groupStatusChanged,
    );
  }

  @override
  NotificationModel copyWith({
    String? id,
    String? recipientUID,
    NotificationType? type,
    String? groupId,
    String? groupTitle,
    String? senderUID,
    String? senderName,
    Map<String, dynamic>? data,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      recipientUID: recipientUID ?? this.recipientUID,
      type: type ?? this.type,
      groupId: groupId ?? this.groupId,
      groupTitle: groupTitle ?? this.groupTitle,
      senderUID: senderUID ?? this.senderUID,
      senderName: senderName ?? this.senderName,
      data: data ?? this.data,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
