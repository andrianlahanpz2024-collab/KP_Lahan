import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile_model.dart';
import 'firestore_collections.dart';

/// Контракт репозиторію для роботи з профілями користувачів у хмарному сховищі
abstract class UserProfileRepository {
  Future<UserProfileModel?> getProfile(String userId);
  Stream<UserProfileModel?> watchProfile(String userId);
  Future<void> saveProfile(UserProfileModel profile);
  Future<void> updateProfileFields(
    String userId,
    Map<String, dynamic> fields,
  );
  Future<UserProfileModel> ensureProfileExists({
    required String userId,
    required String email,
    String? displayName,
    String? photoUrl,
  });
}

/// Firestore-реалізація репозиторію профілів користувачів (`users/{userId}`)
class FirestoreUserProfileRepository implements UserProfileRepository {
  final FirebaseFirestore? _firestoreOverride;

  FirestoreUserProfileRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _docRef(String userId) {
    return _firestore.collection(FirestoreCollections.users).doc(userId);
  }

  @override
  Future<UserProfileModel?> getProfile(String userId) async {
    if (userId.isEmpty) return null;
    final doc = await _docRef(userId).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserProfileModel.fromFirestore(doc);
  }

  @override
  Stream<UserProfileModel?> watchProfile(String userId) {
    if (userId.isEmpty) return Stream.value(null);
    return _docRef(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return UserProfileModel.fromFirestore(doc);
    });
  }

  @override
  Future<void> saveProfile(UserProfileModel profile) async {
    await _docRef(profile.userId).set(
      profile.toFirestore(),
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> updateProfileFields(
    String userId,
    Map<String, dynamic> fields,
  ) async {
    if (userId.isEmpty) return;
    await _docRef(userId).set(
      {
        ...fields,
        'userId': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  @override
  Future<UserProfileModel> ensureProfileExists({
    required String userId,
    required String email,
    String? displayName,
    String? photoUrl,
  }) async {
    final existing = await getProfile(userId);
    if (existing != null) return existing;

    final now = DateTime.now();
    final fallbackName = (displayName != null && displayName.trim().isNotEmpty)
        ? displayName.trim()
        : (email.contains('@') ? email.split('@').first : 'Rider');

    final profile = UserProfileModel(
      userId: userId,
      displayName: fallbackName,
      email: email,
      photoUrl: photoUrl,
      createdAt: now,
      updatedAt: now,
    );
    await saveProfile(profile);
    return profile;
  }
}
