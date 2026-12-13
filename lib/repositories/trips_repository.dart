import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/bike_diary_models.dart';
import 'firestore_collections.dart';

/// Контракт репозиторію поїздок щоденника
abstract class TripsRepository {
  Future<List<TripModel>> getTrips(String userId, {int? limit});
  Stream<List<TripModel>> watchTrips(String userId, {int? limit});
  Future<TripModel> addTrip(String userId, TripModel trip);
  Future<void> updateTrip(String userId, TripModel trip);
  Future<void> deleteTrip(String userId, String tripId);
}

/// Firestore-реалізація репозиторію поїздок (`users/{userId}/trips`)
class FirestoreTripsRepository implements TripsRepository {
  final FirebaseFirestore? _firestoreOverride;

  FirestoreTripsRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _tripsCollection(String userId) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.trips);
  }

  Query<Map<String, dynamic>> _buildQuery(String userId, {int? limit}) {
    Query<Map<String, dynamic>> query = _tripsCollection(userId)
        .orderBy('startedAt', descending: true);
    if (limit != null && limit > 0) {
      query = query.limit(limit);
    }
    return query;
  }

  @override
  Future<List<TripModel>> getTrips(String userId, {int? limit}) async {
    if (userId.isEmpty) return const [];
    final snapshot = await _buildQuery(userId, limit: limit).get();
    return snapshot.docs.map(TripModel.fromFirestore).toList();
  }

  @override
  Stream<List<TripModel>> watchTrips(String userId, {int? limit}) {
    if (userId.isEmpty) return Stream.value(const []);
    return _buildQuery(userId, limit: limit).snapshots().map(
          (snapshot) => snapshot.docs.map(TripModel.fromFirestore).toList(),
        );
  }

  @override
  Future<TripModel> addTrip(String userId, TripModel trip) async {
    final collection = _tripsCollection(userId);
    final docRef = trip.id.isNotEmpty ? collection.doc(trip.id) : collection.doc();
    final prepared = trip.copyWith(id: docRef.id, userId: userId);
    await docRef.set(prepared.toFirestore());
    return prepared;
  }

  @override
  Future<void> updateTrip(String userId, TripModel trip) async {
    final prepared = trip.copyWith(userId: userId);
    await _tripsCollection(userId)
        .doc(trip.id)
        .set(prepared.toFirestore(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteTrip(String userId, String tripId) async {
    await _tripsCollection(userId).doc(tripId).delete();
  }
}
