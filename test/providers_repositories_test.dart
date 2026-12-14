import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_3/models/bike_diary_models.dart';
import 'package:lab_3/providers/auth_provider.dart';
import 'package:lab_3/providers/bike_diary_provider.dart';
import 'package:lab_3/providers/garage_provider.dart';
import 'package:lab_3/providers/media_storage_provider.dart';
import 'package:lab_3/providers/profile_provider.dart';
import 'package:lab_3/repositories/bike_diary_store.dart';
import 'package:lab_3/repositories/bikes_repository.dart';
import 'package:lab_3/repositories/markers_repository.dart';
import 'package:lab_3/repositories/service_entries_repository.dart';
import 'package:lab_3/repositories/storage_repository.dart';
import 'package:lab_3/repositories/trips_repository.dart';
import 'package:lab_3/repositories/user_profile_repository.dart';
import 'package:lab_3/screens/diary/ride_diary_screen.dart';
import 'package:lab_3/screens/garage/bike_health_screen.dart';
import 'package:lab_3/screens/garage/garage_screen.dart';
import 'package:lab_3/screens/home/home_screen.dart';
import 'package:lab_3/screens/home/marker_form_sheet.dart';
import 'package:lab_3/services/local_storage_service.dart';
import 'package:lab_3/services/offline_media_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBikesRepository implements BikesRepository {
  List<BikeModel> bikesToReturn;
  bool shouldThrow;
  bool shouldThrowOnWrite = false;
  final bool persistState;
  int getBikesCalls = 0;
  final List<BikeModel> addedBikes = [];
  final List<BikeModel> updatedBikes = [];
  final List<String> deletedBikeIds = [];
  final List<BikeComponent> updatedComponents = [];

  _FakeBikesRepository({
    required this.bikesToReturn,
    this.shouldThrow = false,
    this.persistState = false,
  });

  @override
  Future<List<BikeModel>> getBikes(String userId) async {
    getBikesCalls++;
    if (shouldThrow) throw Exception('Network error');
    return List<BikeModel>.from(bikesToReturn);
  }

  @override
  Stream<List<BikeModel>> watchBikes(String userId) =>
      Stream.value(List<BikeModel>.from(bikesToReturn));

  @override
  Future<BikeModel> addBike(String userId, BikeModel bike) async {
    if (shouldThrowOnWrite) throw Exception('Write denied');
    addedBikes.add(bike);
    if (persistState) {
      bikesToReturn = [...bikesToReturn, bike];
    }
    return bike;
  }

  @override
  Future<void> updateBike(String userId, BikeModel bike) async {
    if (shouldThrowOnWrite) throw Exception('Update denied');
    updatedBikes.add(bike);
    if (persistState) {
      bikesToReturn = bikesToReturn.map((existing) {
        if (existing.id != bike.id) return existing;
        // Симулюємо Firestore: updateBike оновлює поля документа велосипеда, не чіпаючи підколекцію components.
        return bike.copyWith(components: existing.components);
      }).toList();
    }
  }

  @override
  Future<void> setActiveBike(String userId, String bikeId) async {}

  @override
  Future<void> deleteBike(String userId, String bikeId) async {
    deletedBikeIds.add(bikeId);
  }

  @override
  Future<List<BikeComponent>> getComponents(
    String userId,
    String bikeId,
  ) async {
    final match = bikesToReturn.where((b) => b.id == bikeId);
    return match.isNotEmpty ? match.first.components : const [];
  }

  @override
  Stream<List<BikeComponent>> watchComponents(String userId, String bikeId) =>
      const Stream.empty();

  @override
  Future<void> saveComponents(
    String userId,
    String bikeId,
    List<BikeComponent> components,
  ) async {
    updatedComponents
      ..clear()
      ..addAll(components);
    if (persistState) {
      bikesToReturn = bikesToReturn
          .map(
            (b) => b.id == bikeId
                ? b.copyWith(components: List<BikeComponent>.from(components))
                : b,
          )
          .toList();
    }
  }

  @override
  Future<void> updateComponent(
    String userId,
    String bikeId,
    BikeComponent component,
  ) async {
    updatedComponents.add(component);
    if (persistState) {
      bikesToReturn = bikesToReturn.map((b) {
        if (b.id != bikeId) return b;
        final next = b.components
            .map((c) => c.id == component.id ? component : c)
            .toList();
        return b.copyWith(components: next);
      }).toList();
    }
  }

  @override
  Future<void> deleteComponent(
    String userId,
    String bikeId,
    String componentId,
  ) async {}
}

class _FakeServiceEntriesRepository implements ServiceEntriesRepository {
  List<ServiceEntry> entriesToReturn;
  final bool persistState;
  final List<ServiceEntry> addedEntries = [];
  final List<String> deletedEntryIds = [];

  _FakeServiceEntriesRepository({
    required this.entriesToReturn,
    this.persistState = false,
  });

  @override
  Future<List<ServiceEntry>> getServiceEntries(
    String userId, {
    String? bikeId,
  }) async {
    return entriesToReturn;
  }

  @override
  Stream<List<ServiceEntry>> watchServiceEntries(
    String userId, {
    String? bikeId,
  }) =>
      Stream.value(entriesToReturn);

  @override
  Future<ServiceEntry> addServiceEntry(
    String userId,
    ServiceEntry entry,
  ) async {
    addedEntries.add(entry);
    if (persistState) {
      entriesToReturn = [entry, ...entriesToReturn];
    }
    return entry;
  }

  @override
  Future<void> updateServiceEntry(String userId, ServiceEntry entry) async {}

  @override
  Future<void> deleteServiceEntry(String userId, String entryId) async {
    deletedEntryIds.add(entryId);
  }
}

class _FakeTripsRepository implements TripsRepository {
  List<TripModel> tripsToReturn;
  final List<TripModel> addedTrips = [];
  final List<TripModel> updatedTrips = [];
  final List<String> deletedTripIds = [];

  _FakeTripsRepository({
    required this.tripsToReturn,
  });

  @override
  Future<List<TripModel>> getTrips(String userId, {int? limit}) async {
    return tripsToReturn;
  }

  @override
  Stream<List<TripModel>> watchTrips(String userId, {int? limit}) =>
      Stream.value(tripsToReturn);

  @override
  Future<TripModel> addTrip(String userId, TripModel trip) async {
    addedTrips.add(trip);
    return trip;
  }

  @override
  Future<void> updateTrip(String userId, TripModel trip) async {
    updatedTrips.add(trip);
  }

  @override
  Future<void> deleteTrip(String userId, String tripId) async {
    deletedTripIds.add(tripId);
  }
}

class _FakeMarkersRepository implements MarkersRepository {
  List<MapMarkerModel> markersToReturn;
  final List<MapMarkerModel> addedMarkers = [];
  final List<MapMarkerModel> updatedMarkers = [];
  final List<String> deletedMarkerIds = [];

  _FakeMarkersRepository({required this.markersToReturn});

  @override
  Future<List<MapMarkerModel>> getMarkers(String userId) async =>
      markersToReturn;

  @override
  Stream<List<MapMarkerModel>> watchMarkers(String userId) =>
      Stream.value(markersToReturn);

  @override
  Future<MapMarkerModel> addMarker(MapMarkerModel marker) async {
    addedMarkers.add(marker);
    return marker;
  }

  @override
  Future<void> updateMarker(MapMarkerModel marker) async {
    updatedMarkers.add(marker);
  }

  @override
  Future<void> deleteMarker(String markerId) async {
    deletedMarkerIds.add(markerId);
  }
}

class _FakeUserProfileRepository implements UserProfileRepository {
  UserProfileModel? profile;

  _FakeUserProfileRepository({this.profile});

  @override
  Future<UserProfileModel?> getProfile(String userId) async => profile;

  @override
  Stream<UserProfileModel?> watchProfile(String userId) =>
      Stream.value(profile);

  @override
  Future<void> saveProfile(UserProfileModel profile) async {
    this.profile = profile;
  }

  @override
  Future<void> updateProfileFields(
    String userId,
    Map<String, dynamic> fields,
  ) async {}

  @override
  Future<UserProfileModel> ensureProfileExists({
    required String userId,
    required String email,
    String? displayName,
    String? photoUrl,
  }) async {
    return profile ??
        UserProfileModel(
          userId: userId,
          displayName: displayName ?? 'Rider',
          email: email,
          photoUrl: photoUrl,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
  }
}

class _FakeStorageRepository implements StorageRepository {
  final List<String> uploadedPaths = [];
  final List<String> deletedUrls = [];
  bool shouldThrow = false;

  @override
  Future<String> uploadFile({
    required File file,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  }) async {
    if (shouldThrow) throw Exception('Storage permission denied');
    onProgress?.call(0.5);
    uploadedPaths.add(storagePath);
    onProgress?.call(1.0);
    return 'https://demo.supabase.co/storage/v1/object/public/images/$storagePath';
  }

  @override
  Future<String> uploadBytes({
    required Uint8List data,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  }) async {
    if (shouldThrow) throw Exception('Storage permission denied');
    onProgress?.call(0.5);
    uploadedPaths.add(storagePath);
    onProgress?.call(1.0);
    return 'https://demo.supabase.co/storage/v1/object/public/images/$storagePath';
  }

  @override
  Future<void> deleteByUrl(String downloadUrl) async {
    deletedUrls.add(downloadUrl);
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.init();
    BikeDiaryStore.instance.resetToInitialData();
  });

  testWidgets('GarageScreen loads bikes and components from BikesRepository',
      (WidgetTester tester) async {
    final bikesRepo = _FakeBikesRepository(
      bikesToReturn: [
        const BikeModel(
          id: 'cloud-bike-1',
          userId: 'uid-42',
          brand: 'Orbea',
          model: 'Alma M30',
          category: 'MTB',
          typeLabel: 'XC Hardtail',
          year: 2025,
          colorName: 'Emerald',
          weightKg: 11.4,
          mileageKm: 520,
          isActive: true,
          description: 'Loaded from Firestore repository.',
          components: [
            BikeComponent(
              id: 'comp-1',
              bikeId: 'cloud-bike-1',
              name: 'Drive Chain',
              shortName: 'Chain',
              icon: Icons.link_rounded,
              currentUsage: 100,
              limit: 1500,
              defaultLimit: 1500,
            ),
          ],
        ),
      ],
    );
    final serviceRepo = _FakeServiceEntriesRepository(
      entriesToReturn: [
        ServiceEntry(
          id: 'cloud-srv-1',
          bikeId: 'cloud-bike-1',
          title: 'First Tune',
          componentShortName: 'Chain',
          workType: 'Cleaning & Lube',
          filterCategory: 'Lube',
          notes: 'Cloud entry',
          date: DateTime(2026, 11, 1),
          dateLabel: 'Nov 01, 2026',
          cost: 20,
        ),
      ],
    );

    final garageProvider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await garageProvider.loadGarageData();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ProfileProvider>(
            create: (_) => ProfileProvider(),
          ),
          ChangeNotifierProvider<GarageProvider>.value(value: garageProvider),
          ChangeNotifierProvider<BikeDiaryProvider>(
            create: (_) => BikeDiaryProvider(),
          ),
        ],
        child: const MaterialApp(home: GarageScreen()),
      ),
    );

    expect(bikesRepo.getBikesCalls, 1);
    expect(find.text('Orbea Alma M30'), findsOneWidget);
    expect(find.text('Trek Marlin 7'), findsNothing);
    expect(garageProvider.serviceLogs.single.title, 'First Tune');
  });

  testWidgets('GarageScreen shows SyncErrorBanner and retries on tap',
      (WidgetTester tester) async {
    final bikesRepo = _FakeBikesRepository(
      bikesToReturn: const [],
      shouldThrow: true,
    );
    final serviceRepo = _FakeServiceEntriesRepository(entriesToReturn: const []);
    final garageProvider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await garageProvider.loadGarageData();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ProfileProvider>(
            create: (_) => ProfileProvider(),
          ),
          ChangeNotifierProvider<GarageProvider>.value(value: garageProvider),
          ChangeNotifierProvider<BikeDiaryProvider>(
            create: (_) => BikeDiaryProvider(),
          ),
        ],
        child: const MaterialApp(home: GarageScreen()),
      ),
    );

    expect(find.text('Retry'), findsOneWidget);

    bikesRepo.shouldThrow = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(bikesRepo.getBikesCalls, 2);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Your garage is empty'), findsOneWidget);
  });

  testWidgets(
      'RideDiaryScreen and HomeScreen load trips and markers from repositories',
      (WidgetTester tester) async {
    final tripsRepo = _FakeTripsRepository(
      tripsToReturn: [
        TripModel(
          id: 'cloud-trip-1',
          userId: 'uid-42',
          bikeId: 'cloud-bike-1',
          title: 'Carpathian Climb',
          location: 'Slavske',
          date: DateTime(2026, 10, 20, 9, 0),
          dateTimeLabel: 'Oct 20 · 9:00 AM',
          bikeName: 'Orbea Alma M30',
          distanceKm: 55.4,
          durationMinutes: 160,
          avgSpeedKmh: 20.8,
          maxSpeedKmh: 46.2,
          elevationGainM: 1120,
          notes: 'Cloud synced trip',
          accentColor: const Color(0xFF39D353),
        ),
      ],
    );
    final markersRepo = _FakeMarkersRepository(
      markersToReturn: const [
        MapMarkerModel(
          id: 'cloud-marker-1',
          userId: 'uid-42',
          title: 'Mountain Spring',
          type: MapMarkerType.water,
          xFraction: 0.4,
          yFraction: 0.3,
          distanceKm: 2.4,
          visibility: MarkerVisibility.public,
        ),
      ],
    );

    final diaryProvider = BikeDiaryProvider(
      tripsRepository: tripsRepo,
      markersRepository: markersRepo,
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await diaryProvider.loadAllData();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ProfileProvider>(
            create: (_) => ProfileProvider(),
          ),
          ChangeNotifierProvider<GarageProvider>(
            create: (_) => GarageProvider(),
          ),
          ChangeNotifierProvider<BikeDiaryProvider>.value(value: diaryProvider),
        ],
        child: const MaterialApp(home: RideDiaryScreen()),
      ),
    );

    expect(find.text('Carpathian Climb'), findsOneWidget);
    expect(find.text('September 2026 · 1 ride'), findsOneWidget);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ProfileProvider>(
            create: (_) => ProfileProvider(),
          ),
          ChangeNotifierProvider<GarageProvider>(
            create: (_) => GarageProvider(),
          ),
          ChangeNotifierProvider<BikeDiaryProvider>.value(value: diaryProvider),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('Mountain Spring • 2.4 km'), findsOneWidget);
    // Legacy marker without lat/lng still renders inside FlutterMap MarkerLayer
    expect(find.byIcon(Icons.water_drop_rounded), findsNWidgets(2));
  });

  test('ProfileProvider loads UserProfileModel from UserProfileRepository',
      () async {
    final profileRepo = _FakeUserProfileRepository(
      profile: UserProfileModel(
        userId: 'uid-42',
        displayName: 'Cloud Rider',
        email: 'cloud@example.com',
        photoUrl: 'https://example.com/p.png',
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 10),
        useMiles: true,
        maintenanceAlerts: false,
        emailNotifications: true,
      ),
    );

    final provider = ProfileProvider(
      userProfileRepository: profileRepo,
      userId: 'uid-42',
    );
    await provider.loadProfile();

    expect(provider.displayName, 'Cloud Rider');
    expect(provider.email, 'cloud@example.com');
    expect(provider.useMiles, isTrue);
    expect(provider.maintenanceAlerts, isFalse);
    expect(provider.emailNotifications, isTrue);
  });

  test('GarageProvider CRUD syncs repositories and tracks MutationStatus',
      () async {
    final bikesRepo = _FakeBikesRepository(bikesToReturn: const []);
    final serviceRepo = _FakeServiceEntriesRepository(entriesToReturn: const []);
    final provider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await provider.loadGarageData();
    expect(provider.bikes, isEmpty);

    // Create bike
    final created = await provider.addBike(
      brand: 'Canyon',
      model: 'Grizl',
      category: 'Gravel',
      mileageKm: 100,
      weightKg: 9.8,
      components: const [
        BikeComponent(
          id: 'c-chain',
          name: 'Drive Chain',
          shortName: 'Chain',
          icon: Icons.link_rounded,
          currentUsage: 300,
          limit: 1500,
          defaultLimit: 1500,
        ),
      ],
    );
    expect(created, isNotNull);
    expect(provider.mutationStatus, MutationStatus.success);
    expect(bikesRepo.addedBikes.length, 1);

    // Add service entry with wear counter reset
    final logOk = await provider.addServiceLog(
      bikeId: created!.id,
      componentShortName: 'Chain',
      workType: 'Cleaning & Lube',
      cost: 15,
      notes: 'Waxed chain',
      resetWearCounter: true,
    );
    expect(logOk, isTrue);
    expect(serviceRepo.addedEntries.length, 1);
    expect(bikesRepo.updatedComponents.last.currentUsage, 0);

    // Error state on write failure
    bikesRepo.shouldThrowOnWrite = true;
    final failOk = await provider.updateBike(
      bikeId: created.id,
      fullName: 'Canyon Grail',
      typeLabel: 'Gravel',
      weightKg: 9.5,
      mileageKm: 120,
    );
    expect(failOk, isFalse);
    expect(provider.mutationStatus, MutationStatus.error);
    expect(provider.mutationError, contains('Update denied'));

    // Delete bike also cleans up linked service entries
    bikesRepo.shouldThrowOnWrite = false;
    final delOk = await provider.deleteBike(created.id);
    expect(delOk, isTrue);
    expect(bikesRepo.deletedBikeIds, [created.id]);
    expect(serviceRepo.deletedEntryIds, [serviceRepo.addedEntries.first.id]);
  });

  test(
      'Trip CRUD updates TripsRepository and adjusts bike & component mileage (FR-15, FR-18, FR-19)',
      () async {
    final bikesRepo = _FakeBikesRepository(
      bikesToReturn: const [
        BikeModel(
          id: 'b-1',
          userId: 'uid-42',
          brand: 'Trek',
          model: 'Marlin 7',
          category: 'MTB',
          typeLabel: 'Hardtail MTB',
          year: 2024,
          colorName: 'Blue',
          weightKg: 13.8,
          mileageKm: 1000,
          isActive: true,
          description: 'Primary bike',
          components: [
            BikeComponent(
              id: 'c-chain',
              bikeId: 'b-1',
              name: 'Drive Chain',
              shortName: 'Chain',
              icon: Icons.link_rounded,
              currentUsage: 200,
              limit: 1500,
              defaultLimit: 1500,
              unit: 'km',
            ),
            BikeComponent(
              id: 'c-fork',
              bikeId: 'b-1',
              name: 'Fork',
              shortName: 'Fork',
              icon: Icons.swap_vert_rounded,
              currentUsage: 10,
              limit: 50,
              defaultLimit: 50,
              unit: 'hours',
            ),
          ],
        ),
      ],
    );
    final garageProvider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository:
          _FakeServiceEntriesRepository(entriesToReturn: const []),
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await garageProvider.loadGarageData();

    final tripsRepo = _FakeTripsRepository(tripsToReturn: const []);
    final diaryProvider = BikeDiaryProvider(
      tripsRepository: tripsRepo,
      markersRepository: _FakeMarkersRepository(markersToReturn: const []),
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await diaryProvider.loadAllData();

    final trip = await diaryProvider.addTrip(
      title: 'Evening Ride',
      location: 'Lviv',
      bikeName: 'Trek Marlin 7',
      bikeId: 'b-1',
      distanceKm: 25.0,
      durationMinutes: 60,
      avgSpeedKmh: 25.0,
      maxSpeedKmh: 40.0,
      elevationGainM: 200,
      notes: 'Fast loop',
    );
    expect(trip, isNotNull);
    expect(tripsRepo.addedTrips.length, 1);

    await garageProvider.applyTripDistance(
      bikeId: trip!.bikeId,
      bikeName: trip.bikeName,
      distanceDeltaKm: trip.distanceKm,
    );
    final updatedBike = garageProvider.getBikeById('b-1')!;
    expect(updatedBike.mileageKm, 1025.0);
    expect(updatedBike.components.first.currentUsage, 225.0);
    expect(updatedBike.components.last.currentUsage, 10.0);
    expect(bikesRepo.updatedBikes.last.mileageKm, 1025.0);

    // Delete trip and revert mileage
    await diaryProvider.deleteTrip(trip.id);
    await garageProvider.applyTripDistance(
      bikeId: trip.bikeId,
      bikeName: trip.bikeName,
      distanceDeltaKm: -trip.distanceKm,
    );
    expect(tripsRepo.deletedTripIds, [trip.id]);
    expect(garageProvider.getBikeById('b-1')!.mileageKm, 1000.0);
    expect(garageProvider.getBikeById('b-1')!.components.first.currentUsage, 200.0);
  });

  testWidgets(
      'MarkerFormSheet supports Private visibility and read-only view for other author markers',
      (WidgetTester tester) async {
    final markersRepo = _FakeMarkersRepository(markersToReturn: const []);
    final diaryProvider = BikeDiaryProvider(
      tripsRepository: _FakeTripsRepository(tripsToReturn: const []),
      markersRepository: markersRepo,
      userId: 'uid-current',
      enableRealtimeSync: false,
    );
    await diaryProvider.loadAllData();

    const foreignMarker = MapMarkerModel(
      id: 'm-foreign',
      userId: 'uid-other',
      title: 'Public Pump',
      type: MapMarkerType.repair,
      xFraction: 0.5,
      yFraction: 0.5,
      distanceKm: 1.0,
      visibility: MarkerVisibility.public,
    );
    const unownedMarker = MapMarkerModel(
      id: 'marker-1',
      title: 'Water station',
      type: MapMarkerType.water,
      xFraction: 0.28,
      yFraction: 0.31,
      distanceKm: 0.8,
      visibility: MarkerVisibility.public,
    );
    const ownedMarker = MapMarkerModel(
      id: 'm-owned',
      userId: 'uid-current',
      title: 'My Trailhead',
      type: MapMarkerType.trailhead,
      xFraction: 0.4,
      yFraction: 0.6,
      distanceKm: 2.3,
      visibility: MarkerVisibility.public,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BikeDiaryProvider>.value(value: diaryProvider),
          ChangeNotifierProvider<MediaStorageProvider>(
            create: (_) => MediaStorageProvider(),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    onPressed: () => MarkerFormSheet.show(ctx),
                    child: const Text('New Marker Sheet'),
                  ),
                  TextButton(
                    onPressed: () => MarkerFormSheet.show(
                      ctx,
                      existingMarker: foreignMarker,
                    ),
                    child: const Text('Foreign Marker Sheet'),
                  ),
                  TextButton(
                    onPressed: () => MarkerFormSheet.show(
                      ctx,
                      existingMarker: unownedMarker,
                    ),
                    child: const Text('Unowned Marker Sheet'),
                  ),
                  TextButton(
                    onPressed: () => MarkerFormSheet.show(
                      ctx,
                      existingMarker: ownedMarker,
                    ),
                    child: const Text('Owned Marker Sheet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Create private marker inside modal bottom sheet
    await tester.tap(find.text('New Marker Sheet'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Home Garage');
    await tester.ensureVisible(find.text('Private'));
    await tester.tap(find.text('Private'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save Marker'));
    await tester.tap(find.text('Save Marker'));
    await tester.pumpAndSettle();

    expect(markersRepo.addedMarkers.single.visibility, MarkerVisibility.private);
    expect(markersRepo.addedMarkers.single.userId, 'uid-current');

    // Foreign public marker opens read-only
    await tester.tap(find.text('Foreign Marker Sheet'));
    await tester.pumpAndSettle();

    expect(
      find.text('Public marker by another rider (read-only)'),
      findsOneWidget,
    );
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Save Changes'), findsNothing);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);
    await tester.ensureVisible(find.text('Close'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Unowned/seeded marker (empty userId) also opens read-only when signed in
    await tester.tap(find.text('Unowned Marker Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Marker Details'), findsOneWidget);
    expect(
      find.text('Public marker by another rider (read-only)'),
      findsOneWidget,
    );
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Save Changes'), findsNothing);
    expect(find.text('Upload'), findsNothing);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);
    await tester.ensureVisible(find.text('Close'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Owned marker shows Edit & Delete controls
    await tester.tap(find.text('Owned Marker Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Marker'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
  });

  test(
      'MediaStorageProvider uploads media via StorageRepository and tracks progress & errors',
      () async {
    final storageRepo = _FakeStorageRepository();
    final storageProvider = MediaStorageProvider(
      storageRepository: storageRepo,
      userId: 'uid-42',
    );
    expect(storageProvider.status, UploadStatus.idle);

    final avatarUrl = await storageProvider.uploadAvatar(
      bytes: Uint8List.fromList([1, 2, 3, 4]),
      fileName: 'profile.png',
    );
    expect(avatarUrl, startsWith('https://demo.supabase.co/storage/v1/object/public/images/users/uid-42/avatar/'));
    expect(storageProvider.status, UploadStatus.success);
    expect(storageProvider.progress, 1.0);
    expect(storageProvider.lastUploadedUrl, avatarUrl);

    final supabaseRepo = SupabaseStorageRepository(bucket: 'images');
    expect(
      supabaseRepo.extractObjectPathFromUrl(avatarUrl!),
      startsWith('users/uid-42/avatar/'),
    );

    final bikeUrl = await storageProvider.uploadBikePhoto(
      bikeId: 'bike-1',
      bytes: Uint8List.fromList([5, 6, 7]),
      fileName: 'trek.jpg',
    );
    expect(bikeUrl, contains('users/uid-42/bikes/bike-1/'));

    final tripUrl = await storageProvider.uploadTripPhoto(
      tripId: 'trip-1',
      bytes: Uint8List.fromList([8, 9]),
      fileName: 'ride.webp',
    );
    expect(tripUrl, contains('users/uid-42/trips/trip-1/'));

    final markerUrl = await storageProvider.uploadMarkerPhoto(
      markerId: 'marker-1',
      bytes: Uint8List.fromList([10]),
      fileName: 'spring.jpg',
    );
    expect(markerUrl, contains('users/uid-42/markers/marker-1/'));

    // Error state handling
    storageRepo.shouldThrow = true;
    final failedUrl = await storageProvider.uploadAvatar(
      bytes: Uint8List.fromList([1]),
      fileName: 'bad.jpg',
    );
    expect(failedUrl, isNull);
    expect(storageProvider.status, UploadStatus.error);
    expect(storageProvider.errorMessage, contains('Storage permission denied'));

    // Delete file
    final deleted = await storageProvider.deleteFileByUrl(bikeUrl!);
    expect(deleted, isTrue);
    expect(storageRepo.deletedUrls, [bikeUrl]);
  });

  testWidgets(
      'Resetting short custom component "a" resets only "a" (not Drive Chain) and persists across restart',
      (WidgetTester tester) async {
    const initialBike = BikeModel(
      id: 'bike-1',
      userId: 'uid-42',
      brand: 'bike',
      model: '1',
      category: 'MTB',
      typeLabel: 'Hardtail MTB',
      year: 2026,
      colorName: 'Black',
      weightKg: 13.0,
      mileageKm: 77.02,
      isActive: true,
      description: 'Test bike',
      components: [
        BikeComponent(
          id: 'comp-chain',
          bikeId: 'bike-1',
          name: 'Drive Chain',
          shortName: 'Chain',
          icon: Icons.link_rounded,
          currentUsage: 77.02,
          limit: 2000,
          defaultLimit: 2000,
        ),
        BikeComponent(
          id: 'comp-pads',
          bikeId: 'bike-1',
          name: 'Brake Pads',
          shortName: 'Brake Pads',
          icon: Icons.album_outlined,
          currentUsage: 77.02,
          limit: 1500,
          defaultLimit: 1500,
        ),
        BikeComponent(
          id: 'comp-cassette',
          bikeId: 'bike-1',
          name: 'Cassette',
          shortName: 'Cassette',
          icon: Icons.settings_outlined,
          currentUsage: 39.88,
          limit: 4000,
          defaultLimit: 4000,
        ),
        BikeComponent(
          id: 'comp-a',
          bikeId: 'bike-1',
          name: 'a',
          shortName: 'a',
          icon: Icons.build_circle_outlined,
          currentUsage: 76.02,
          limit: 0.1,
          defaultLimit: 0.1,
          isCustom: true,
        ),
      ],
    );

    final bikesRepo = _FakeBikesRepository(
      bikesToReturn: const [initialBike],
      persistState: true,
    );
    final serviceRepo = _FakeServiceEntriesRepository(
      entriesToReturn: const [],
      persistState: true,
    );
    final garageProvider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await garageProvider.loadGarageData();

    final profileProvider = ProfileProvider();
    await profileProvider.setUnitSystem(MeasurementUnitSystem.metricMeters);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ProfileProvider>.value(value: profileProvider),
          ChangeNotifierProvider<GarageProvider>.value(value: garageProvider),
        ],
        child: const MaterialApp(home: BikeHealthScreen(bikeId: 'bike-1')),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll down to component "a" and tap its Reset button
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);

    final resetButtons = find.text('Reset');
    expect(resetButtons, findsAtLeastNWidgets(2));
    await tester.ensureVisible(resetButtons.last);
    await tester.tap(resetButtons.last);
    await tester.pumpAndSettle();

    expect(find.text('New Maintenance Entry'), findsOneWidget);
    await tester.ensureVisible(find.text('Save & Reset Wear'));
    await tester.tap(find.text('Save & Reset Wear'));
    await tester.pumpAndSettle();

    // Only "a" must be reset to 0 in Firestore and store; Drive Chain & others stay unchanged.
    expect(bikesRepo.updatedComponents.single.id, 'comp-a');
    expect(bikesRepo.updatedComponents.single.currentUsage, 0.0);

    final bikeAfterReset = garageProvider.getBikeById('bike-1')!;
    expect(
      bikeAfterReset.components.firstWhere((c) => c.id == 'comp-chain').currentUsage,
      closeTo(77.02, 0.001),
    );
    expect(
      bikeAfterReset.components.firstWhere((c) => c.id == 'comp-pads').currentUsage,
      closeTo(77.02, 0.001),
    );
    expect(
      bikeAfterReset.components.firstWhere((c) => c.id == 'comp-cassette').currentUsage,
      closeTo(39.88, 0.001),
    );
    expect(
      bikeAfterReset.components.firstWhere((c) => c.id == 'comp-a').currentUsage,
      0.0,
    );

    // Simulate full app restart with a brand new GarageProvider reading from repository & prefs
    final restartedProvider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await restartedProvider.loadGarageData();
    final restartedBike = restartedProvider.getBikeById('bike-1')!;
    expect(
      restartedBike.components.firstWhere((c) => c.id == 'comp-a').currentUsage,
      0.0,
    );
    expect(
      restartedBike.components.firstWhere((c) => c.id == 'comp-chain').currentUsage,
      closeTo(77.02, 0.001),
    );
  });

  test(
      'Two rides apply identical meters to all tracked components, refresh notifies listeners, and offline changes survive restart',
      () async {
    const initialBike = BikeModel(
      id: 'bike-1',
      userId: 'uid-42',
      brand: 'bike',
      model: '1',
      category: 'MTB',
      typeLabel: 'Hardtail MTB',
      year: 2026,
      colorName: 'Black',
      weightKg: 13.0,
      mileageKm: 0.0,
      isActive: true,
      description: 'Test bike',
      components: [
        BikeComponent(
          id: 'comp-chain',
          bikeId: 'bike-1',
          name: 'Drive Chain',
          shortName: 'Chain',
          icon: Icons.link_rounded,
          currentUsage: 0.0,
          limit: 2000,
          defaultLimit: 2000,
        ),
        BikeComponent(
          id: 'comp-pads',
          bikeId: 'bike-1',
          name: 'Brake Pads',
          shortName: 'Brake Pads',
          icon: Icons.album_outlined,
          currentUsage: 0.0,
          limit: 1500,
          defaultLimit: 1500,
        ),
        BikeComponent(
          id: 'comp-cassette',
          bikeId: 'bike-1',
          name: 'Cassette',
          shortName: 'Cassette',
          icon: Icons.settings_outlined,
          currentUsage: 0.0,
          limit: 4000,
          defaultLimit: 4000,
        ),
        BikeComponent(
          id: 'comp-a',
          bikeId: 'bike-1',
          name: 'a',
          shortName: 'a',
          icon: Icons.build_circle_outlined,
          currentUsage: 0.0,
          limit: 0.1,
          defaultLimit: 0.1,
          isCustom: true,
        ),
      ],
    );

    final bikesRepo = _FakeBikesRepository(
      bikesToReturn: const [initialBike],
      persistState: true,
    );
    final serviceRepo = _FakeServiceEntriesRepository(
      entriesToReturn: const [],
      persistState: true,
    );

    var isOnline = true;
    final provider = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      offlineMediaService: OfflineMediaService(
        connectivityCheck: () async => isOnline,
      ),
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await provider.loadGarageData();

    // Two consecutive rides online -> every tracked km component advances equally (37.1 km)
    await provider.applyTripDistance(bikeId: 'bike-1', distanceDeltaKm: 12.5);
    await provider.applyTripDistance(bikeId: 'bike-1', distanceDeltaKm: 24.6);

    for (final c in provider.getBikeById('bike-1')!.components) {
      expect(c.currentUsage, closeTo(37.1, 0.001));
    }
    for (final c in bikesRepo.bikesToReturn.single.components) {
      expect(c.currentUsage, closeTo(37.1, 0.001));
    }

    // Pull-to-refresh notifies listeners on success
    var notifyCount = 0;
    provider.addListener(() => notifyCount++);
    await provider.refreshBikeComponents('bike-1');
    expect(notifyCount, greaterThanOrEqualTo(1));

    // Offline ride (+5.0 km) + offline reset of "a" must survive app restart and sync once online
    isOnline = false;
    await provider.applyTripDistance(bikeId: 'bike-1', distanceDeltaKm: 5.0);
    await provider.addServiceLog(
      bikeId: 'bike-1',
      componentId: 'comp-a',
      componentShortName: 'a',
      workType: 'Part Replacement',
      cost: 0,
      notes: 'Offline reset of a',
      resetWearCounter: true,
    );
    expect(provider.hasPendingGarageSync, isTrue);

    // App restarts while still offline -> pending local state is NOT overwritten by old repo snapshot
    final offlineRestart = GarageProvider(
      bikesRepository: bikesRepo,
      serviceEntriesRepository: serviceRepo,
      offlineMediaService: OfflineMediaService(
        connectivityCheck: () async => isOnline,
      ),
      userId: 'uid-42',
      enableRealtimeSync: false,
    );
    await offlineRestart.loadGarageData();
    final offlineBike = offlineRestart.getBikeById('bike-1')!;
    expect(
      offlineBike.components.firstWhere((c) => c.id == 'comp-chain').currentUsage,
      closeTo(42.1, 0.001),
    );
    expect(
      offlineBike.components.firstWhere((c) => c.id == 'comp-a').currentUsage,
      0.0,
    );

    // Device reconnects -> loadGarageData flushes pending queue cleanly into repository
    isOnline = true;
    await offlineRestart.loadGarageData();
    expect(offlineRestart.hasPendingGarageSync, isFalse);
    expect(
      bikesRepo.bikesToReturn.single.components
          .firstWhere((c) => c.id == 'comp-chain')
          .currentUsage,
      closeTo(42.1, 0.001),
    );
    expect(
      bikesRepo.bikesToReturn.single.components
          .firstWhere((c) => c.id == 'comp-a')
          .currentUsage,
      0.0,
    );
  });
}
