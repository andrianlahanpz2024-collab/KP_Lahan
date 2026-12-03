import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../models/bike_diary_models.dart';

/// Сховище статичних даних застосунку з підтримкою CRUD для Bike, Components, Service і Trip
class BikeDiaryStore extends ChangeNotifier {
  BikeDiaryStore._() {
    resetToInitialData();
  }

  static final BikeDiaryStore instance = BikeDiaryStore._();

  final List<BikeModel> _bikes = [];
  final List<ServiceEntry> _serviceEntries = [];
  final List<TripModel> _trips = [];
  final List<MapMarkerModel> _markers = [];

  List<BikeModel> get bikes => List.unmodifiable(_bikes);
  List<ServiceEntry> get allServiceEntries => List.unmodifiable(_serviceEntries);
  List<TripModel> get trips => List.unmodifiable(_trips);
  List<MapMarkerModel> get markers => List.unmodifiable(_markers);

  BikeModel? get activeBike {
    if (_bikes.isEmpty) return null;
    for (final b in _bikes) {
      if (b.isActive) return b;
    }
    return _bikes.first;
  }

  BikeModel? getBikeById(String? id) {
    if (_bikes.isEmpty) return null;
    if (id == null) return activeBike ?? _bikes.first;
    for (final b in _bikes) {
      if (b.id == id) return b;
    }
    return _bikes.first;
  }

  TripModel? getTripById(String? id) {
    if (_trips.isEmpty) return null;
    if (id == null) return _trips.first;
    for (final t in _trips) {
      if (t.id == id) return t;
    }
    return _trips.first;
  }

  List<ServiceEntry> getServiceEntriesForBike(String bikeId) {
    return _serviceEntries.where((e) => e.bikeId == bikeId).toList();
  }

  double getTotalServiceCostForBike(String bikeId) {
    return getServiceEntriesForBike(bikeId).fold<double>(
      0,
      (sum, entry) => sum + entry.cost,
    );
  }

  double get totalBikesMileage =>
      _bikes.fold<double>(0, (sum, bike) => sum + bike.mileageKm);

  double get totalTripsDistance =>
      _trips.fold<double>(0, (sum, trip) => sum + trip.distanceKm);

  String get formattedTotalTripsDuration {
    final totalMins =
        _trips.fold<int>(0, (sum, trip) => sum + trip.durationMinutes);
    final h = totalMins ~/ 60;
    final m = totalMins % 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  /// Ініціалізація захардкодженими даними (зручно також для тестів)
  void resetToInitialData() {
    _bikes
      ..clear()
      ..addAll([
        const BikeModel(
          id: 'bike-trek-marlin-7',
          brand: 'Trek',
          model: 'Marlin 7',
          category: 'MTB',
          typeLabel: 'Hardtail MTB',
          year: 2024,
          colorName: 'Alpine Blue',
          weightKg: 13.8,
          mileageKm: 2418,
          isActive: true,
          description: 'Primary trail and commute mountain bike. Tubeless setup.',
          imageAsset: 'assets/images/trek_marlin_7.jpg',
          components: [
            BikeComponent(
              id: 'comp-chain',
              name: 'Drive Chain',
              shortName: 'Chain',
              icon: Icons.link_rounded,
              currentUsage: 140,
              limit: 1500,
              defaultLimit: 1500,
            ),
            BikeComponent(
              id: 'comp-pads',
              name: 'Brake Pads (Front & Rear)',
              shortName: 'Brake Pads',
              icon: Icons.album_outlined,
              currentUsage: 1200,
              limit: 1500,
              defaultLimit: 1500,
            ),
            BikeComponent(
              id: 'comp-tires',
              name: 'Tires & Sealant',
              shortName: 'Tires',
              icon: Icons.trip_origin_rounded,
              currentUsage: 1420,
              limit: 3000,
              defaultLimit: 3000,
            ),
            BikeComponent(
              id: 'comp-cassette',
              name: 'Cassette (Rear Cogs)',
              shortName: 'Cassette',
              icon: Icons.settings_outlined,
              currentUsage: 3800,
              limit: 4000,
              defaultLimit: 4000,
            ),
            BikeComponent(
              id: 'comp-fork',
              name: 'Suspension Fork',
              shortName: 'Fork',
              icon: Icons.swap_vert_rounded,
              currentUsage: 45,
              limit: 50,
              defaultLimit: 50,
              unit: 'hours',
            ),
            BikeComponent(
              id: 'comp-bb',
              name: 'Bottom Bracket (BB)',
              shortName: 'Bottom Bracket',
              icon: Icons.radio_button_checked_rounded,
              currentUsage: 400,
              limit: 5000,
              defaultLimit: 5000,
              isTracked: false,
            ),
            BikeComponent(
              id: 'comp-hubs',
              name: 'Wheel Bearings / Hubs',
              shortName: 'Wheel Bearings',
              icon: Icons.toll_rounded,
              currentUsage: 900,
              limit: 6000,
              defaultLimit: 6000,
              isTracked: false,
            ),
            BikeComponent(
              id: 'comp-fluid',
              name: 'Hydraulic Brake Fluid',
              shortName: 'Brake Fluid',
              icon: Icons.water_drop_outlined,
              currentUsage: 800,
              limit: 4000,
              defaultLimit: 4000,
              isTracked: false,
            ),
          ],
        ),
        const BikeModel(
          id: 'bike-cannondale-topstone',
          brand: 'Cannondale',
          model: 'Topstone',
          category: 'Gravel',
          typeLabel: 'Gravel',
          year: 2023,
          colorName: 'Gravel Gray',
          weightKg: 10.2,
          mileageKm: 828,
          isActive: false,
          description: 'All-road gravel build for river trails and climbs.',
          components: [
            BikeComponent(
              id: 'comp-top-chain',
              name: 'Drive Chain',
              shortName: 'Chain',
              icon: Icons.link_rounded,
              currentUsage: 1350,
              limit: 1500,
              defaultLimit: 1500,
            ),
            BikeComponent(
              id: 'comp-top-tires',
              name: 'Tires & Sealant',
              shortName: 'Tires',
              icon: Icons.trip_origin_rounded,
              currentUsage: 2650,
              limit: 3000,
              defaultLimit: 3000,
            ),
            BikeComponent(
              id: 'comp-top-pads',
              name: 'Brake Pads (Front & Rear)',
              shortName: 'Brake Pads',
              icon: Icons.album_outlined,
              currentUsage: 420,
              limit: 1500,
              defaultLimit: 1500,
            ),
          ],
        ),
      ]);

    _serviceEntries
      ..clear()
      ..addAll([
        ServiceEntry(
          id: 'srv-1',
          bikeId: 'bike-trek-marlin-7',
          title: 'Drive Chain Lube',
          componentShortName: 'Chain',
          workType: 'Cleaning & Lube',
          filterCategory: 'Lube',
          notes: 'Cleaned, degreased, and lubricated for wet trail conditions.',
          date: DateTime(2026, 10, 12),
          dateLabel: '12 days ago',
          cost: 0.00,
          resetCounter: true,
        ),
        ServiceEntry(
          id: 'srv-2',
          bikeId: 'bike-trek-marlin-7',
          title: 'Brake Pads Replacement',
          componentShortName: 'Brake Pads',
          workType: 'Part Replacement',
          filterCategory: 'Replacements',
          notes: 'Front and rear pads replaced; rotors cleaned and aligned.',
          date: DateTime(2026, 6, 14),
          dateLabel: 'Jun 14, 2026',
          cost: 35.00,
        ),
        ServiceEntry(
          id: 'srv-3',
          bikeId: 'bike-trek-marlin-7',
          title: 'Fork 50h Service',
          componentShortName: 'Fork',
          workType: 'Complete Overhaul',
          filterCategory: 'Maintenance',
          notes: 'Lower-leg service, fresh oil, seals inspected.',
          date: DateTime(2026, 5, 2),
          dateLabel: 'May 02, 2026',
          cost: 80.00,
        ),
      ]);

    _trips
      ..clear()
      ..addAll([
        TripModel(
          id: 'trip-1',
          title: 'Lakeside Sunrise Loop',
          location: 'Lake Union, Seattle',
          date: DateTime(2026, 9, 29, 7, 12),
          dateTimeLabel: 'Today · 7:12 AM',
          bikeName: 'Trek Marlin 7',
          distanceKm: 32.6,
          durationMinutes: 88,
          avgSpeedKmh: 22.3,
          maxSpeedKmh: 41.8,
          elevationGainM: 384,
          notes:
              'Cool morning ride around the lake. The new tires felt fast on the wet corners—stopped at Gas Works for sunrise.',
          accentColor: AppColors.primary,
        ),
        TripModel(
          id: 'trip-2',
          title: 'Cedar River Gravel',
          location: 'Renton Trailhead',
          date: DateTime(2026, 9, 27, 16, 40),
          dateTimeLabel: 'Sep 27 · 4:40 PM',
          bikeName: 'Cannondale Topstone',
          distanceKm: 44.2,
          durationMinutes: 126,
          avgSpeedKmh: 21.0,
          maxSpeedKmh: 37.4,
          elevationGainM: 512,
          notes:
              'Smooth crushed-gravel climb along the river corridor with crisp late-afternoon light.',
          accentColor: const Color(0xFFF28E36),
        ),
        TripModel(
          id: 'trip-3',
          title: 'Discovery Park Spin',
          location: 'Magnolia, Seattle',
          date: DateTime(2026, 9, 24, 18, 18),
          dateTimeLabel: 'Sep 24 · 6:18 PM',
          bikeName: 'Trek Marlin 7',
          distanceKm: 18.7,
          durationMinutes: 52,
          avgSpeedKmh: 21.6,
          maxSpeedKmh: 39.2,
          elevationGainM: 246,
          notes:
              'Quick evening spin out to the bluff loop before sunset with light coastal wind.',
          accentColor: const Color(0xFF5AC8FA),
        ),
      ]);

    _markers
      ..clear()
      ..addAll([
        const MapMarkerModel(
          id: 'marker-1',
          title: 'Water station',
          type: MapMarkerType.water,
          xFraction: 0.28,
          yFraction: 0.31,
          distanceKm: 0.8,
          notes: 'Filtered drinking water refill fountain near the path.',
        ),
        const MapMarkerModel(
          id: 'marker-2',
          title: 'Repair shop',
          type: MapMarkerType.repair,
          xFraction: 0.74,
          yFraction: 0.24,
          distanceKm: 1.2,
          notes: 'Public repair stand, air pump, and bike tools.',
        ),
      ]);

    notifyListeners();
  }

  void setActiveBike(String bikeId) {
    if (!_bikes.any((b) => b.id == bikeId)) return;
    for (int i = 0; i < _bikes.length; i++) {
      _bikes[i] = _bikes[i].copyWith(isActive: _bikes[i].id == bikeId);
    }
    notifyListeners();
  }

  // ===================== BIKE CRUD =====================

  BikeModel addBike({
    required String brand,
    required String model,
    required String category,
    required double mileageKm,
    required double weightKg,
    required List<BikeComponent> components,
    bool makeActive = false,
  }) {
    final id = 'bike-${DateTime.now().microsecondsSinceEpoch}';
    if (makeActive) {
      for (int i = 0; i < _bikes.length; i++) {
        _bikes[i] = _bikes[i].copyWith(isActive: false);
      }
    }
    final newBike = BikeModel(
      id: id,
      brand: brand.trim(),
      model: model.trim(),
      category: category,
      typeLabel: category == 'MTB' ? 'Hardtail MTB' : category,
      year: DateTime.now().year,
      colorName: 'Matte Emerald',
      weightKg: weightKg,
      mileageKm: mileageKm,
      isActive: makeActive || _bikes.isEmpty,
      description: 'Custom bicycle added to Bike Diary garage.',
      components: components,
    );
    _bikes.add(newBike);
    notifyListeners();
    return newBike;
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
    final index = _bikes.indexWhere((b) => b.id == bikeId);
    if (index == -1) return;

    final parts = fullName.trim().split(RegExp(r'\s+'));
    final brand = parts.isNotEmpty ? parts.first : 'Bike';
    final model = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    String category = _bikes[index].category;
    final lowerType = typeLabel.toLowerCase();
    if (lowerType.contains('mtb')) {
      category = 'MTB';
    } else if (lowerType.contains('gravel')) {
      category = 'Gravel';
    } else if (lowerType.contains('road')) {
      category = 'Road';
    } else if (lowerType.contains('city')) {
      category = 'City';
    }

    if (isActive == true) {
      for (int i = 0; i < _bikes.length; i++) {
        _bikes[i] = _bikes[i].copyWith(isActive: false);
      }
    }

    _bikes[index] = _bikes[index].copyWith(
      brand: brand,
      model: model,
      typeLabel: typeLabel,
      category: category,
      weightKg: weightKg,
      mileageKm: mileageKm,
      description: description != null && description.trim().isNotEmpty
          ? description.trim()
          : _bikes[index].description,
      isActive: isActive ?? _bikes[index].isActive,
    );
    notifyListeners();
  }

  void loadFromStorage({
    List<BikeModel>? bikes,
    List<ServiceEntry>? serviceLogs,
  }) {
    if (bikes != null && bikes.isNotEmpty) {
      _bikes
        ..clear()
        ..addAll(bikes);
    }
    if (serviceLogs != null) {
      _serviceEntries
        ..clear()
        ..addAll(serviceLogs);
    }
    notifyListeners();
  }

  void deleteBike(String bikeId) {
    _bikes.removeWhere((b) => b.id == bikeId);
    _serviceEntries.removeWhere((e) => e.bikeId == bikeId);
    if (_bikes.isNotEmpty && !_bikes.any((b) => b.isActive)) {
      _bikes[0] = _bikes[0].copyWith(isActive: true);
    }
    notifyListeners();
  }

  // ===================== COMPONENTS CRUD =====================

  void updateTrackedComponents({
    required String bikeId,
    required List<BikeComponent> updatedComponents,
  }) {
    final index = _bikes.indexWhere((b) => b.id == bikeId);
    if (index == -1) return;
    _bikes[index] = _bikes[index].copyWith(components: updatedComponents);
    notifyListeners();
  }

  void updateComponentLimit({
    required String bikeId,
    required String componentId,
    required double newLimit,
  }) {
    final bikeIndex = _bikes.indexWhere((b) => b.id == bikeId);
    if (bikeIndex == -1) return;

    final updated = _bikes[bikeIndex].components.map((comp) {
      if (comp.id == componentId) {
        return comp.copyWith(limit: newLimit);
      }
      return comp;
    }).toList();

    _bikes[bikeIndex] = _bikes[bikeIndex].copyWith(components: updated);
    notifyListeners();
  }

  void updateComponent({
    required String bikeId,
    required BikeComponent updatedComponent,
  }) {
    final bikeIndex = _bikes.indexWhere((b) => b.id == bikeId);
    if (bikeIndex == -1) return;

    final updated = _bikes[bikeIndex].components.map((comp) {
      return comp.id == updatedComponent.id ? updatedComponent : comp;
    }).toList();

    _bikes[bikeIndex] = _bikes[bikeIndex].copyWith(components: updated);
    notifyListeners();
  }

  void deleteComponent({
    required String bikeId,
    required String componentId,
  }) {
    final bikeIndex = _bikes.indexWhere((b) => b.id == bikeId);
    if (bikeIndex == -1) return;

    final updated = _bikes[bikeIndex]
        .components
        .where((comp) => comp.id != componentId)
        .toList();

    _bikes[bikeIndex] = _bikes[bikeIndex].copyWith(components: updated);
    notifyListeners();
  }

  // ===================== SERVICE CRUD =====================

  void addServiceEntry({
    required String bikeId,
    required String componentShortName,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
    String dateLabel = 'Oct 12, 2026',
  }) {
    final category = _mapWorkTypeToCategory(workType);
    final entry = ServiceEntry(
      id: 'srv-${DateTime.now().microsecondsSinceEpoch}',
      bikeId: bikeId,
      title: '$componentShortName $workType',
      componentShortName: componentShortName,
      workType: workType,
      filterCategory: category,
      notes: notes.trim().isEmpty
          ? '$workType completed for $componentShortName.'
          : notes.trim(),
      date: DateTime.now(),
      dateLabel: dateLabel,
      cost: cost,
      resetCounter: resetWearCounter,
    );
    _serviceEntries.insert(0, entry);

    if (resetWearCounter) {
      _resetComponentUsage(bikeId, componentShortName);
    }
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
    final index = _serviceEntries.indexWhere((e) => e.id == entryId);
    if (index == -1) return;

    final existing = _serviceEntries[index];
    _serviceEntries[index] = existing.copyWith(
      title: '$componentShortName $workType',
      componentShortName: componentShortName,
      workType: workType,
      filterCategory: _mapWorkTypeToCategory(workType),
      cost: cost,
      notes: notes.trim(),
      resetCounter: resetWearCounter,
    );

    if (resetWearCounter) {
      _resetComponentUsage(existing.bikeId, componentShortName);
    }
    notifyListeners();
  }

  void deleteServiceEntry(String entryId) {
    _serviceEntries.removeWhere((e) => e.id == entryId);
    notifyListeners();
  }

  void _resetComponentUsage(String bikeId, String componentShortName) {
    final bikeIndex = _bikes.indexWhere((b) => b.id == bikeId);
    if (bikeIndex == -1) return;

    final updated = _bikes[bikeIndex].components.map((c) {
      if (c.shortName.toLowerCase() == componentShortName.toLowerCase() ||
          c.name.toLowerCase().contains(componentShortName.toLowerCase())) {
        return c.copyWith(currentUsage: 0);
      }
      return c;
    }).toList();

    _bikes[bikeIndex] = _bikes[bikeIndex].copyWith(components: updated);
  }

  String _mapWorkTypeToCategory(String workType) {
    if (workType.contains('Lube')) return 'Lube';
    if (workType.contains('Replacement')) return 'Replacements';
    return 'Maintenance';
  }

  // ===================== TRIP CRUD =====================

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
    final trip = TripModel(
      id: 'trip-${DateTime.now().microsecondsSinceEpoch}',
      title: title.trim(),
      location: location.trim(),
      date: DateTime.now(),
      dateTimeLabel: 'Just now',
      bikeName: bikeName,
      distanceKm: distanceKm,
      durationMinutes: durationMinutes,
      avgSpeedKmh: avgSpeedKmh,
      maxSpeedKmh: maxSpeedKmh,
      elevationGainM: elevationGainM,
      notes: notes.trim(),
      accentColor: AppColors.primary,
    );
    _trips.insert(0, trip);
    notifyListeners();
    return trip;
  }

  void updateTrip(TripModel updatedTrip) {
    final index = _trips.indexWhere((t) => t.id == updatedTrip.id);
    if (index == -1) return;
    _trips[index] = updatedTrip;
    notifyListeners();
  }

  void deleteTrip(String tripId) {
    _trips.removeWhere((t) => t.id == tripId);
    notifyListeners();
  }

  // ===================== MAP MARKER CRUD =====================

  MapMarkerModel addMarker({
    required String title,
    required MapMarkerType type,
    required double xFraction,
    required double yFraction,
    required double distanceKm,
    String notes = '',
  }) {
    final marker = MapMarkerModel(
      id: 'marker-${DateTime.now().microsecondsSinceEpoch}',
      title: title.trim(),
      type: type,
      xFraction: xFraction,
      yFraction: yFraction,
      distanceKm: distanceKm,
      notes: notes.trim(),
    );
    _markers.add(marker);
    notifyListeners();
    return marker;
  }

  void updateMarker(MapMarkerModel updatedMarker) {
    final index = _markers.indexWhere((m) => m.id == updatedMarker.id);
    if (index == -1) return;
    _markers[index] = updatedMarker;
    notifyListeners();
  }

  void deleteMarker(String markerId) {
    _markers.removeWhere((m) => m.id == markerId);
    notifyListeners();
  }
}
