import 'package:cloud_firestore/cloud_firestore.dart';
import '../repositories/firestore_collections.dart';

/// Модель сповіщення про знос деталей або планове ТО (`users/{userId}/notifications/{notificationId}`)
class AppNotificationModel {
  final String id;
  final String userId;
  final String? bikeId;
  final String? componentId;
  final String type;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool isRead;
  final bool emailSent;

  const AppNotificationModel({
    required this.id,
    required this.userId,
    this.bikeId,
    this.componentId,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
    this.emailSent = false,
  });

  AppNotificationModel copyWith({
    String? id,
    String? userId,
    String? bikeId,
    String? componentId,
    String? type,
    String? title,
    String? message,
    DateTime? createdAt,
    bool? isRead,
    bool? emailSent,
  }) {
    return AppNotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      bikeId: bikeId ?? this.bikeId,
      componentId: componentId ?? this.componentId,
      type: type ?? this.type,
      title: title ?? this.title,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      emailSent: emailSent ?? this.emailSent,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'userId': userId,
        'bikeId': bikeId,
        'componentId': componentId,
        'type': type,
        'title': title,
        'message': message,
        'createdAt': Timestamp.fromDate(createdAt),
        'isRead': isRead,
        'emailSent': emailSent,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'bikeId': bikeId,
        'componentId': componentId,
        'type': type,
        'title': title,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'isRead': isRead,
        'emailSent': emailSent,
      };

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) =>
      AppNotificationModel.fromMap(json);

  factory AppNotificationModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    return AppNotificationModel(
      id: id ?? (map['id'] as String?) ?? '',
      userId: (map['userId'] as String?) ?? '',
      bikeId: map['bikeId'] as String?,
      componentId: map['componentId'] as String?,
      type: (map['type'] as String?) ?? 'wear_warning',
      title: (map['title'] as String?) ?? 'Maintenance Reminder',
      message: (map['message'] as String?) ?? '',
      createdAt: FirestoreCollections.parseDate(map['createdAt']),
      isRead: (map['isRead'] as bool?) ?? false,
      emailSent: (map['emailSent'] as bool?) ?? false,
    );
  }

  factory AppNotificationModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return AppNotificationModel.fromMap(doc.data() ?? const {}, id: doc.id);
  }
}
