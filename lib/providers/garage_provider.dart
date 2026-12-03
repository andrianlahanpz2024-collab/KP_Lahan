import 'dart:async';
import 'package:flutter/material.dart';
import '../models/bike_diary_models.dart';
import '../repositories/bike_diary_store.dart';
import '../services/local_storage_service.dart';

/// Провайдер гаража, компонентів та журналу обслуговування з персистентністю через LocalStorageService
class GarageProvider extends ChangeNotifier {
  final BikeDiaryStore _store;
  final LocalStorageService _storage;

  bool _isLoading = false;
  ComponentStatusFilter _componentFilter = ComponentStatusFilter.all;
  bool _sortNewestFirst = true;

  GarageProvider({
    BikeDiaryStore? store,
    LocalStorageService? storage,
  })  : _store = store ?? BikeDiaryStore.instance,
        _storage = storage ?? LocalStorageService.instance {
    final cachedBikes = _storage.getCachedBikes();
    final cachedLogs = _storage.getCachedServiceLogs();
    if (cachedBikes != null || cachedLogs != null) {
      _store.loadFromStorage(bikes: cachedBikes, serviceLogs: cachedLogs);
    }
  }

  bool get isLoading => _isLoading;
  ComponentStatusFilter get componentFilter => _componentFilter;
  bool get sortNewestFirst => _sortNewestFirst;

  List<BikeModel> get bikes => _store.bikes;
  List<ServiceEntry> get serviceLogs => _store.allServiceEntries;
  BikeModel? get activeBike => _store.activeBike;
  double get totalBikesMileage => _store.totalBikesMileage;

  BikeModel? getBikeById(String? id) => _store.getBikeById(id);

  List<ServiceEntry> getServiceEntriesForBike(String bikeId) =>
      _store.getServiceEntriesForBike(bikeId);

  double getTotalServiceCostForBike(String bikeId) =>
      _store.getTotalServiceCostForBike(bikeId);

  // ===================== READ, FILTER & SORT =====================

  void setComponentFilter(ComponentStatusFilter filter) {
    _componentFilter = filter;
    notifyListeners();
  }

  List<BikeComponent> get filteredComponents {
    final active = activeBike;
    if (active == null) return const [];
    return filteredComponentsForBike(active.id);
  }

  List<BikeComponent> filteredComponentsForBike(String bikeId) {
    final bike = getBikeById(bikeId);
    if (bike == null) return const [];
    final tracked = bike.trackedComponents;
    switch (_componentFilter) {
      case ComponentStatusFilter.all:
        return tracked;
      case ComponentStatusFilter.safe:
        return tracked.where((c) => c.status == ComponentStatus.safe).toList();
      case ComponentStatusFilter.warning:
        return tracked
            .where((c) => c.status == ComponentStatus.warning)
            .toList();
      case ComponentStatusFilter.critical:
        return tracked
            .where((c) => c.status == ComponentStatus.critical)
            .toList();
    }
  }

  void setServiceSortNewestFirst(bool newestFirst) {
    _sortNewestFirst = newestFirst;
    notifyListeners();
  }

  void toggleServiceSortOrder() {
    _sortNewestFirst = !_sortNewestFirst;
    notifyListeners();
  }

  List<ServiceEntry> get sortedServiceLogs {
    final list = List<ServiceEntry>.from(_store.allServiceEntries);
    list.sort(
      (a, b) =>
          _sortNewestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date),
    );
    return list;
  }

  List<ServiceEntry> sortedServiceLogsForBike(
    String bikeId, {
    String categoryFilter = 'All',
  }) {
    final source = _store.getServiceEntriesForBike(bikeId);
    final list = categoryFilter == 'All'
        ? List<ServiceEntry>.from(source)
        : source.where((e) => e.filterCategory == categoryFilter).toList();
    list.sort(
      (a, b) =>
          _sortNewestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date),
    );
    return list;
  }

  // ===================== LOAD & PERSIST =====================

  Future<void> loadGarageData({Duration delay = Duration.zero}) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      final savedBikes = await _storage.loadBikes();
      final savedLogs = await _storage.loadServiceLogs();
      if (savedBikes != null || savedLogs != null) {
        _store.loadFromStorage(bikes: savedBikes, serviceLogs: savedLogs);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _persist() {
    unawaited(_storage.saveBikes(_store.bikes));
    unawaited(_storage.saveServiceLogs(_store.allServiceEntries));
  }

  // ===================== FULL CRUD =====================

  void setActiveBike(String bikeId) {
    _store.setActiveBike(bikeId);
    _persist();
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
    final bike = _store.addBike(
      brand: brand,
      model: model,
      category: category,
      mileageKm: mileageKm,
      weightKg: weightKg,
      components: components,
      makeActive: makeActive,
    );
    _persist();
    notifyListeners();
    return bike;
  }

  void updateBike({
    required String bikeId,
    required String fullName,
    required String typeLabel,
    required double weightKg,
    required double mileageKm,
    String? description,
    bool? isActive,
  }) {
    _store.updateBike(
      bikeId: bikeId,
      fullName: fullName,
      typeLabel: typeLabel,
      weightKg: weightKg,
      mileageKm: mileageKm,
      description: description,
      isActive: isActive,
    );
    _persist();
    notifyListeners();
  }

  void deleteBike(String bikeId) {
    _store.deleteBike(bikeId);
    _persist();
    notifyListeners();
  }

  void updateComponent({
    required String bikeId,
    required BikeComponent updatedComponent,
  }) {
    _store.updateComponent(
      bikeId: bikeId,
      updatedComponent: updatedComponent,
    );
    _persist();
    notifyListeners();
  }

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
    _persist();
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
    _persist();
    notifyListeners();
  }

  void deleteComponent({
    required String bikeId,
    required String componentId,
  }) {
    _store.deleteComponent(bikeId: bikeId, componentId: componentId);
    _persist();
    notifyListeners();
  }

  void addServiceLog({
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
    _persist();
    notifyListeners();
  }

  void updateServiceLog({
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
    _persist();
    notifyListeners();
  }

  void deleteServiceLog(String entryId) {
    _store.deleteServiceEntry(entryId);
    _persist();
    notifyListeners();
  }
}
