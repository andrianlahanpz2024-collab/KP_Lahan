import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/bike_diary_models.dart';
import 'firestore_collections.dart';

/// Контракт репозиторію журналу технічного обслуговування
abstract class ServiceEntriesRepository {
  Future<List<ServiceEntry>> getServiceEntries(
    String userId, {
    String? bikeId,
  });
  Stream<List<ServiceEntry>> watchServiceEntries(
    String userId, {
    String? bikeId,
  });
  Future<ServiceEntry> addServiceEntry(String userId, ServiceEntry entry);
  Future<void> updateServiceEntry(String userId, ServiceEntry entry);
  Future<void> deleteServiceEntry(String userId, String entryId);
}

/// Firestore-реалізація журналу ТО (`users/{userId}/serviceEntries`)
class FirestoreServiceEntriesRepository implements ServiceEntriesRepository {
  final FirebaseFirestore? _firestoreOverride;

  FirestoreServiceEntriesRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _entriesCollection(String userId) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.serviceEntries);
  }

  Query<Map<String, dynamic>> _buildQuery(String userId, {String? bikeId}) {
    final base = _entriesCollection(userId);
    // Уникаємо потреби в складеному індексі при фільтрі за bikeId — сортуємо на клієнті
    if (bikeId != null && bikeId.isNotEmpty) {
      return base.where('bikeId', isEqualTo: bikeId);
    }
    return base.orderBy('date', descending: true);
  }

  List<ServiceEntry> _mapAndSort(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final items = snapshot.docs.map(ServiceEntry.fromFirestore).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  @override
  Future<List<ServiceEntry>> getServiceEntries(
    String userId, {
    String? bikeId,
  }) async {
    if (userId.isEmpty) return const [];
    final snapshot = await _buildQuery(userId, bikeId: bikeId).get();
    return _mapAndSort(snapshot);
  }

  @override
  Stream<List<ServiceEntry>> watchServiceEntries(
    String userId, {
    String? bikeId,
  }) {
    if (userId.isEmpty) return Stream.value(const []);
    return _buildQuery(userId, bikeId: bikeId)
        .snapshots()
        .map(_mapAndSort);
  }

  @override
  Future<ServiceEntry> addServiceEntry(
    String userId,
    ServiceEntry entry,
  ) async {
    final collection = _entriesCollection(userId);
    final docRef = entry.id.isNotEmpty ? collection.doc(entry.id) : collection.doc();
    final prepared = entry.copyWith(id: docRef.id);
    await docRef.set(prepared.toFirestore());
    return prepared;
  }

  @override
  Future<void> updateServiceEntry(String userId, ServiceEntry entry) async {
    await _entriesCollection(userId)
        .doc(entry.id)
        .set(entry.toFirestore(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteServiceEntry(String userId, String entryId) async {
    await _entriesCollection(userId).doc(entryId).delete();
  }
}
