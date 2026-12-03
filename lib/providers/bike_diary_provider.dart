import 'package:flutter/material.dart';
import '../models/bike_diary_models.dart';
import '../repositories/bike_diary_store.dart';

/// Провайдер керування списковими структурами даних (3.3) та CRUD-операціями (3.4)
class BikeDiaryProvider extends ChangeNotifier {
  final BikeDiaryStore _store;

  bool _isLoading = false;
  bool _isLoaded = true;
  String? _errorMessage;

  BikeDiaryProvider({BikeDiaryStore? store})
      : _store = store ?? BikeDiaryStore.instance;

  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  String? get errorMessage => _errorMessage;

  List<BikeModel> get bikes => _store.bikes;
  List<ServiceEntry> get allServiceEntries => _store.allServiceEntries;
  List<TripModel> get trips => _store.trips;
  List<MapMarkerModel> get markers => _store.markers;

  BikeModel? get activeBike => _store.activeBike;
  double get totalBikesMileage => _store.totalBikesMileage;
  double get totalTripsDistance => _store.totalTripsDistance;
  String get formattedTotalTripsDuration => _store.formattedTotalTripsDuration;

  BikeModel? getBikeById(String? id) => _store.getBikeById(id);
  TripModel? getTripById(String? id) => _store.getTripById(id);
  List<ServiceEntry> getServiceEntriesForBike(String bikeId) =>
      _store.getServiceEntriesForBike(bikeId);
  double getTotalServiceCostForBike(String bikeId) =>
      _store.getTotalServiceCostForBike(bikeId);

  // 3.3 Завантаження / оновлення спискових структур даних
  Future<void> loadAllData({Duration delay = Duration.zero}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      _isLoaded = true;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void resetToInitialData() {
    _store.resetToInitialData();
    _isLoading = false;
    _isLoaded = true;
    _errorMessage = null;
    notifyListeners();
  }

  // ===================== 3.4 BIKE CRUD =====================

  void setActiveBike(String bikeId) {
    _store.setActiveBike(bikeId);
    notifyListeners();
  }

  BikeModel addBike({
    required String brand,
    required String model,
    required String category,
    required double mileageKm,
    required double weightKg,
    required List<BikeComponent> components,
    bool makeActive = false,
  }) {
    final added = _store.addBike(
      brand: brand,
      model: model,
      category: category,
      mileageKm: mileageKm,
      weightKg: weightKg,
      components: components,
      makeActive: makeActive,
    );
    notifyListeners();
    return added;
  }

  void updateBike({
    required String bikeId,
    required String fullName,
    required String typeLabel,
    required double weightKg,
    required double mileageKm,
    bool? isActive,
  }) {
    _store.updateBike(
      bikeId: bikeId,
      fullName: fullName,
      typeLabel: typeLabel,
      weightKg: weightKg,
      mileageKm: mileageKm,
      isActive: isActive,
    );
    notifyListeners();
  }

  void deleteBike(String bikeId) {
    _store.deleteBike(bikeId);
    notifyListeners();
  }

  // ===================== 3.4 COMPONENT CRUD =====================

  void updateComponentLimit({
    required String bikeId,
    required String componentId,
    required double newLimit,
  }) {
    _store.updateComponentLimit(
      bikeId: bikeId,
      componentId: componentId,
      newLimit: newLimit,
    );
    notifyListeners();
  }

  void updateTrackedComponents({
    required String bikeId,
    required List<BikeComponent> updatedComponents,
  }) {
    _store.updateTrackedComponents(
      bikeId: bikeId,
      updatedComponents: updatedComponents,
    );
    notifyListeners();
  }

  // ===================== 3.4 SERVICE CRUD =====================

  void addServiceEntry({
    required String bikeId,
    required String componentShortName,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
    String dateLabel = 'Oct 12, 2026',
  }) {
    _store.addServiceEntry(
      bikeId: bikeId,
      componentShortName: componentShortName,
      workType: workType,
      cost: cost,
      notes: notes,
      resetWearCounter: resetWearCounter,
      dateLabel: dateLabel,
    );
    notifyListeners();
  }

  void updateServiceEntry({
    required String entryId,
    required String componentShortName,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
  }) {
    _store.updateServiceEntry(
      entryId: entryId,
      componentShortName: componentShortName,
      workType: workType,
      cost: cost,
      notes: notes,
      resetWearCounter: resetWearCounter,
    );
    notifyListeners();
  }

  void deleteServiceEntry(String entryId) {
    _store.deleteServiceEntry(entryId);
    notifyListeners();
  }

  // ===================== 3.4 TRIP CRUD =====================

  TripModel addTrip({
    required String title,
    required String location,
    required String bikeName,
    required double distanceKm,
    required int durationMinutes,
    required double avgSpeedKmh,
    required double maxSpeedKmh,
    required int elevationGainM,
    required String notes,
  }) {
    final added = _store.addTrip(
      title: title,
      location: location,
      bikeName: bikeName,
      distanceKm: distanceKm,
      durationMinutes: durationMinutes,
      avgSpeedKmh: avgSpeedKmh,
      maxSpeedKmh: maxSpeedKmh,
      elevationGainM: elevationGainM,
      notes: notes,
    );
    notifyListeners();
    return added;
  }

  void updateTrip(TripModel updatedTrip) {
    _store.updateTrip(updatedTrip);
    notifyListeners();
  }

  void deleteTrip(String tripId) {
    _store.deleteTrip(tripId);
    notifyListeners();
  }

  // ===================== 3.4 MAP MARKER CRUD =====================

  MapMarkerModel addMarker({
    required String title,
    required MapMarkerType type,
    required double xFraction,
    required double yFraction,
    required double distanceKm,
    String notes = '',
  }) {
    final added = _store.addMarker(
      title: title,
      type: type,
      xFraction: xFraction,
      yFraction: yFraction,
      distanceKm: distanceKm,
      notes: notes,
    );
    notifyListeners();
    return added;
  }

  void updateMarker(MapMarkerModel updatedMarker) {
    _store.updateMarker(updatedMarker);
    notifyListeners();
  }

  void deleteMarker(String markerId) {
    _store.deleteMarker(markerId);
    notifyListeners();
  }
}
