import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/bike_diary_models.dart';
import 'firestore_collections.dart';

/// Контракт репозиторію користувацьких та публічних маркерів на мапі
abstract class MarkersRepository {
  Future<List<MapMarkerModel>> getMarkers(String userId);
  Stream<List<MapMarkerModel>> watchMarkers(String userId);
  Future<MapMarkerModel> addMarker(MapMarkerModel marker);
  Future<void> updateMarker(MapMarkerModel marker);
  Future<void> deleteMarker(String markerId);
}

/// Firestore-реалізація репозиторію маркерів (`markers/{markerId}`)
class FirestoreMarkersRepository implements MarkersRepository {
  final FirebaseFirestore? _firestoreOverride;

  FirestoreMarkersRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _markersCollection =>
      _firestore.collection(FirestoreCollections.markers);

  Query<Map<String, dynamic>> _visibleMarkersQuery(String userId) {
    // Запит узгоджений із Firestore Rules: повертає лише публічні або власні мітки
    if (userId.isNotEmpty) {
      return _markersCollection.where(
        Filter.or(
          Filter('visibility', isEqualTo: MarkerVisibility.public.name),
          Filter('userId', isEqualTo: userId),
        ),
      );
    }
    return _markersCollection.where(
      'visibility',
      isEqualTo: MarkerVisibility.public.name,
    );
  }

  @override
  Future<List<MapMarkerModel>> getMarkers(String userId) async {
    final snapshot = await _visibleMarkersQuery(userId).get();
    return snapshot.docs.map(MapMarkerModel.fromFirestore).toList();
  }

  @override
  Stream<List<MapMarkerModel>> watchMarkers(String userId) {
    return _visibleMarkersQuery(userId).snapshots().map(
          (snapshot) =>
              snapshot.docs.map(MapMarkerModel.fromFirestore).toList(),
        );
  }

  @override
  Future<MapMarkerModel> addMarker(MapMarkerModel marker) async {
    final docRef = marker.id.isNotEmpty
        ? _markersCollection.doc(marker.id)
        : _markersCollection.doc();
    final prepared = marker.copyWith(
      id: docRef.id,
      createdAt: marker.createdAt ?? DateTime.now(),
    );
    await docRef.set(prepared.toFirestore());
    return prepared;
  }

  @override
  Future<void> updateMarker(MapMarkerModel marker) async {
    await _markersCollection
        .doc(marker.id)
        .set(marker.toFirestore(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteMarker(String markerId) async {
    await _markersCollection.doc(markerId).delete();
  }
}
