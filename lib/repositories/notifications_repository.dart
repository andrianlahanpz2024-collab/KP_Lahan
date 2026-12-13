import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/notification_model.dart';
import 'firestore_collections.dart';

/// Контракт репозиторію сповіщень та нагадувань про обслуговування
abstract class NotificationsRepository {
  Future<List<AppNotificationModel>> getNotifications(String userId);
  Stream<List<AppNotificationModel>> watchNotifications(String userId);
  Future<AppNotificationModel> addNotification(
    String userId,
    AppNotificationModel notification,
  );
  Future<void> markAsRead(
    String userId,
    String notificationId, {
    bool isRead = true,
  });
  Future<void> deleteNotification(String userId, String notificationId);
}

/// Firestore-реалізація репозиторію сповіщень (`users/{userId}/notifications`)
class FirestoreNotificationsRepository implements NotificationsRepository {
  final FirebaseFirestore? _firestoreOverride;

  FirestoreNotificationsRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _notificationsCollection(
    String userId,
  ) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.notifications);
  }

  @override
  Future<List<AppNotificationModel>> getNotifications(String userId) async {
    if (userId.isEmpty) return const [];
    final snapshot = await _notificationsCollection(userId)
        .orderBy('createdAt', descending: true)
        .get();
    return snapshot.docs.map(AppNotificationModel.fromFirestore).toList();
  }

  @override
  Stream<List<AppNotificationModel>> watchNotifications(String userId) {
    if (userId.isEmpty) return Stream.value(const []);
    return _notificationsCollection(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(AppNotificationModel.fromFirestore).toList(),
        );
  }

  @override
  Future<AppNotificationModel> addNotification(
    String userId,
    AppNotificationModel notification,
  ) async {
    final collection = _notificationsCollection(userId);
    final docRef = notification.id.isNotEmpty
        ? collection.doc(notification.id)
        : collection.doc();
    final prepared = notification.copyWith(id: docRef.id, userId: userId);
    await docRef.set(prepared.toFirestore());
    return prepared;
  }

  @override
  Future<void> markAsRead(
    String userId,
    String notificationId, {
    bool isRead = true,
  }) async {
    await _notificationsCollection(userId)
        .doc(notificationId)
        .update({'isRead': isRead});
  }

  @override
  Future<void> deleteNotification(String userId, String notificationId) async {
    await _notificationsCollection(userId).doc(notificationId).delete();
  }
}
