import 'package:equatable/equatable.dart';
import 'package:secret_santa/core/enums/notification_type.dart';

class NotificationEntity extends Equatable {
  final String id;
  final String recipientUID;
  final NotificationType type;
  final String groupId;
  final String groupTitle;
  final String? senderUID;
  final String? senderName;
  final Map<String, dynamic>? data;
  final bool isRead;
  final DateTime createdAt;

  const NotificationEntity({
    required this.id,
    required this.recipientUID,
    required this.type,
    required this.groupId,
    required this.groupTitle,
    this.senderUID,
    this.senderName,
    this.data,
    required this.isRead,
    required this.createdAt,
  });

  NotificationEntity copyWith({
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
    return NotificationEntity(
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

  @override
  List<Object?> get props => [
        id,
        recipientUID,
        type,
        groupId,
        groupTitle,
        senderUID,
        senderName,
        data,
        isRead,
        createdAt,
      ];
}
