import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/bike_diary_models.dart';
import 'firestore_collections.dart';

/// Контракт репозиторію велосипедів та їхніх компонентів
abstract class BikesRepository {
  Future<List<BikeModel>> getBikes(String userId);
  Stream<List<BikeModel>> watchBikes(String userId);
  Future<BikeModel> addBike(String userId, BikeModel bike);
  Future<void> updateBike(String userId, BikeModel bike);
  Future<void> setActiveBike(String userId, String bikeId);
  Future<void> deleteBike(String userId, String bikeId);

  Future<List<BikeComponent>> getComponents(String userId, String bikeId);
  Stream<List<BikeComponent>> watchComponents(String userId, String bikeId);
  Future<void> saveComponents(
    String userId,
    String bikeId,
    List<BikeComponent> components,
  );
  Future<void> updateComponent(
    String userId,
    String bikeId,
    BikeComponent component,
  );
  Future<void> deleteComponent(
    String userId,
    String bikeId,
    String componentId,
  );
}

/// Firestore-реалізація репозиторію гаража (`users/{userId}/bikes/{bikeId}/components`)
class FirestoreBikesRepository implements BikesRepository {
  final FirebaseFirestore? _firestoreOverride;

  FirestoreBikesRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _bikesCollection(String userId) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.bikes);
  }

  CollectionReference<Map<String, dynamic>> _componentsCollection(
    String userId,
    String bikeId,
  ) {
    return _bikesCollection(userId)
        .doc(bikeId)
        .collection(FirestoreCollections.components);
  }

  Future<List<BikeModel>> _hydrateBikes(
    String userId,
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    return Future.wait(
      snapshot.docs.map((doc) async {
        final components = await getComponents(userId, doc.id);
        return BikeModel.fromFirestore(doc, components: components);
      }),
    );
  }

  @override
  Future<List<BikeModel>> getBikes(String userId) async {
    if (userId.isEmpty) return const [];
    final snapshot = await _bikesCollection(userId).get();
    return _hydrateBikes(userId, snapshot);
  }

  @override
  Stream<List<BikeModel>> watchBikes(String userId) {
    if (userId.isEmpty) return Stream.value(const []);
    return _bikesCollection(userId)
        .snapshots()
        .asyncMap((snapshot) => _hydrateBikes(userId, snapshot));
  }

  @override
  Future<BikeModel> addBike(String userId, BikeModel bike) async {
    final bikesRef = _bikesCollection(userId);
    final docRef = bike.id.isNotEmpty ? bikesRef.doc(bike.id) : bikesRef.doc();
    final bikeToSave = bike.copyWith(
      id: docRef.id,
      userId: userId,
      components: bike.components
          .map((c) => c.copyWith(bikeId: docRef.id))
          .toList(),
    );

    final batch = _firestore.batch();
    if (bikeToSave.isActive) {
      final existing = await bikesRef.get();
      for (final doc in existing.docs) {
        if (doc.id != docRef.id) {
          batch.update(doc.reference, {'isActive': false});
        }
      }
    }

    batch.set(docRef, bikeToSave.toFirestore());
    final compRef = _componentsCollection(userId, docRef.id);
    for (final component in bikeToSave.components) {
      final targetCompRef = component.id.isNotEmpty
          ? compRef.doc(component.id)
          : compRef.doc();
      final prepared = component.copyWith(
        id: targetCompRef.id,
        bikeId: docRef.id,
      );
      batch.set(targetCompRef, prepared.toFirestore());
    }

    await batch.commit();
    return bikeToSave;
  }

  Future<void> _addBikeUpdateToBatch(
    WriteBatch batch,
    String userId,
    BikeModel bike,
  ) async {
    final bikesRef = _bikesCollection(userId);
    if (bike.isActive) {
      final existing = await bikesRef.get();
      for (final doc in existing.docs) {
        if (doc.id != bike.id) {
          batch.update(doc.reference, {'isActive': false});
        }
      }
    }

    final prepared = bike.copyWith(userId: userId);
    batch.set(
      bikesRef.doc(bike.id),
      prepared.toFirestore(),
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> updateBike(String userId, BikeModel bike) async {
    final batch = _firestore.batch();
    await _addBikeUpdateToBatch(batch, userId, bike);
    await batch.commit();
  }

  /// Атомарно оновлює пробіг велосипеда та його компоненти одним Firestore WriteBatch.
  Future<void> updateBikeWithComponents(String userId, BikeModel bike) async {
    final batch = _firestore.batch();
    await _addBikeUpdateToBatch(batch, userId, bike);

    final compRef = _componentsCollection(userId, bike.id);
    for (final component in bike.components) {
      final docRef =
          component.id.isNotEmpty ? compRef.doc(component.id) : compRef.doc();
      final prepared = component.copyWith(
        id: docRef.id,
        bikeId: bike.id,
        updatedAt: component.updatedAt ?? DateTime.now(),
      );
      batch.set(docRef, prepared.toFirestore(), SetOptions(merge: true));
    }
    await batch.commit();
  }

  @override
  Future<void> setActiveBike(String userId, String bikeId) async {
    final existing = await _bikesCollection(userId).get();
    final batch = _firestore.batch();
    for (final doc in existing.docs) {
      batch.update(doc.reference, {'isActive': doc.id == bikeId});
    }
    await batch.commit();
  }

  @override
  Future<void> deleteBike(String userId, String bikeId) async {
    final compSnap = await _componentsCollection(userId, bikeId).get();
    final batch = _firestore.batch();
    for (final doc in compSnap.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_bikesCollection(userId).doc(bikeId));
    await batch.commit();
  }

  @override
  Future<List<BikeComponent>> getComponents(
    String userId,
    String bikeId,
  ) async {
    if (userId.isEmpty || bikeId.isEmpty) return const [];
    final snapshot = await _componentsCollection(userId, bikeId).get();
    return snapshot.docs
        .map((doc) => BikeComponent.fromFirestore(doc, bikeId: bikeId))
        .toList();
  }

  @override
  Stream<List<BikeComponent>> watchComponents(String userId, String bikeId) {
    if (userId.isEmpty || bikeId.isEmpty) return Stream.value(const []);
    return _componentsCollection(userId, bikeId).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => BikeComponent.fromFirestore(doc, bikeId: bikeId))
              .toList(),
        );
  }

  @override
  Future<void> saveComponents(
    String userId,
    String bikeId,
    List<BikeComponent> components,
  ) async {
    final compRef = _componentsCollection(userId, bikeId);
    final existing = await compRef.get();
    final incomingIds = components.map((c) => c.id).where((id) => id.isNotEmpty).toSet();

    final batch = _firestore.batch();
    for (final doc in existing.docs) {
      if (!incomingIds.contains(doc.id)) {
        batch.delete(doc.reference);
      }
    }
    for (final component in components) {
      final docRef =
          component.id.isNotEmpty ? compRef.doc(component.id) : compRef.doc();
      final prepared = component.copyWith(id: docRef.id, bikeId: bikeId);
      batch.set(docRef, prepared.toFirestore(), SetOptions(merge: true));
    }
    batch.set(
      _bikesCollection(userId).doc(bikeId),
      {'componentsUpdatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  @override
  Future<void> updateComponent(
    String userId,
    String bikeId,
    BikeComponent component,
  ) async {
    final docRef = _componentsCollection(userId, bikeId).doc(component.id);
    final prepared = component.copyWith(
      bikeId: bikeId,
      updatedAt: DateTime.now(),
    );
    final batch = _firestore.batch();
    batch.set(docRef, prepared.toFirestore(), SetOptions(merge: true));
    batch.set(
      _bikesCollection(userId).doc(bikeId),
      {'componentsUpdatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  @override
  Future<void> deleteComponent(
    String userId,
    String bikeId,
    String componentId,
  ) async {
    final batch = _firestore.batch();
    batch.delete(_componentsCollection(userId, bikeId).doc(componentId));
    batch.set(
      _bikesCollection(userId).doc(bikeId),
      {'componentsUpdatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
    await batch.commit();
  }
}
