import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lab_3/core/widgets/media_picker_sheet.dart';
import 'package:lab_3/core/widgets/trip_route_map_preview.dart';
import 'package:lab_3/models/bike_diary_models.dart';
import 'package:lab_3/providers/auth_provider.dart';
import 'package:lab_3/providers/bike_diary_provider.dart';
import 'package:lab_3/providers/garage_provider.dart';
import 'package:lab_3/providers/media_storage_provider.dart';
import 'package:lab_3/providers/profile_provider.dart';
import 'package:lab_3/repositories/bike_diary_store.dart';
import 'package:lab_3/repositories/storage_repository.dart';
import 'package:lab_3/repositories/trips_repository.dart';
import 'package:lab_3/screens/diary/ride_diary_screen.dart';
import 'package:lab_3/screens/diary/trip_details_screen.dart';
import 'package:lab_3/screens/diary/trip_form_sheet.dart';
import 'package:lab_3/screens/home/home_screen.dart';
import 'package:lab_3/screens/settings/settings_screen.dart';
import 'package:lab_3/services/local_storage_service.dart';
import 'package:lab_3/services/location_service.dart';
import 'package:lab_3/services/offline_media_service.dart';
import 'package:lab_3/services/ride_metrics_calculator.dart';

class _InMemoryTripsRepository implements TripsRepository {
  final List<TripModel> savedTrips = [];

  @override
  Future<List<TripModel>> getTrips(String userId, {int? limit}) async =>
      List.unmodifiable(savedTrips);

  @override
  Stream<List<TripModel>> watchTrips(String userId, {int? limit}) =>
      Stream.value(List.unmodifiable(savedTrips));

  @override
  Future<TripModel> addTrip(String userId, TripModel trip) async {
    savedTrips.removeWhere((t) => t.id == trip.id);
    savedTrips.insert(0, trip);
    return trip;
  }

  @override
  Future<void> updateTrip(String userId, TripModel trip) async {
    final idx = savedTrips.indexWhere((t) => t.id == trip.id);
    if (idx != -1) {
      savedTrips[idx] = trip;
    } else {
      savedTrips.insert(0, trip);
    }
  }

  @override
  Future<void> deleteTrip(String userId, String tripId) async {
    savedTrips.removeWhere((t) => t.id == tripId);
  }
}

class _RecordingStorageRepository implements StorageRepository {
  final List<String> uploadedPaths = [];
  final List<String?> uploadedContentTypes = [];
  final List<String> deletedUrls = [];

  @override
  Future<String> uploadFile({
    required File file,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.5);
    uploadedPaths.add(storagePath);
    uploadedContentTypes.add(contentType);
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
    onProgress?.call(0.5);
    uploadedPaths.add(storagePath);
    uploadedContentTypes.add(contentType);
    onProgress?.call(1.0);
    return 'https://demo.supabase.co/storage/v1/object/public/images/$storagePath';
  }

  @override
  Future<void> deleteByUrl(String downloadUrl) async {
    deletedUrls.add(downloadUrl);
  }
}

Widget _wrapTestApp(
  Widget child, {
  ProfileProvider? profileProvider,
  BikeDiaryProvider? bikeDiaryProvider,
  MediaStorageProvider? mediaStorageProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
      profileProvider != null
          ? ChangeNotifierProvider<ProfileProvider>.value(
              value: profileProvider,
            )
          : ChangeNotifierProvider<ProfileProvider>(
              create: (_) => ProfileProvider(),
            ),
      ChangeNotifierProvider<GarageProvider>(create: (_) => GarageProvider()),
      bikeDiaryProvider != null
          ? ChangeNotifierProvider<BikeDiaryProvider>.value(
              value: bikeDiaryProvider,
            )
          : ChangeNotifierProvider<BikeDiaryProvider>(
              create: (_) => BikeDiaryProvider(),
            ),
      mediaStorageProvider != null
          ? ChangeNotifierProvider<MediaStorageProvider>.value(
              value: mediaStorageProvider,
            )
          : ChangeNotifierProvider<MediaStorageProvider>(
              create: (_) => MediaStorageProvider(),
            ),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.init();
    BikeDiaryStore.instance.resetToInitialData();
  });

  group('RideMetricsTracker', () {
    test('returns zeros when no GPS movement occurs', () {
      final tracker = RideMetricsTracker();
      tracker.start(timestamp: DateTime(2026, 12, 12, 10, 0));
      for (var i = 0; i < 45; i++) {
        tracker.tickSecond();
      }
      final summary = tracker.stop(endedAt: DateTime(2026, 12, 12, 10, 0, 45));

      expect(summary.distanceMeters, 0.0);
      expect(summary.distanceKm, 0.0);
      expect(summary.elapsedSeconds, 45);
      expect(summary.durationMinutes, 1);
      expect(summary.avgSpeedKmh, 0.0);
      expect(summary.maxSpeedKmh, 0.0);
      expect(summary.elevationGainM, 0);
      expect(summary.routePoints, isEmpty);
    });

    test('calculates distance, exact avg speed from seconds, peak speed, and climbs', () {
      final tracker = RideMetricsTracker();
      final t0 = DateTime(2026, 12, 12, 10, 0, 0);
      tracker.start(
        initialPoint: const LatLng(49.8397, 24.0297),
        initialAltitude: 280.0,
        initialSampleTimestamp: t0,
        timestamp: t0,
      );

      // Step 1: move ~111 m north over 20s (~20 km/h) and climb +4.0 m
      for (var i = 0; i < 20; i++) {
        tracker.tickSecond();
      }
      final recorded1 = tracker.recordSample(
        LocationSample(
          latitude: 49.8407,
          longitude: 24.0297,
          altitude: 284.0,
          speedMps: 6.5, // 23.4 km/h
          accuracyMeters: 8.0,
          timestamp: t0.add(const Duration(seconds: 20)),
        ),
      );
      expect(recorded1, isTrue);

      // Step 2: move ~111 m further over 20s, peak sensor speed 9.0 m/s (32.4 km/h),
      // small +1.2 m ripple (< 2m hysteresis) should not add elevation gain yet.
      for (var i = 0; i < 20; i++) {
        tracker.tickSecond();
      }
      final recorded2 = tracker.recordSample(
        LocationSample(
          latitude: 49.8417,
          longitude: 24.0297,
          altitude: 285.2,
          speedMps: 9.0,
          accuracyMeters: 6.0,
          timestamp: t0.add(const Duration(seconds: 40)),
        ),
      );
      expect(recorded2, isTrue);

      // Step 3: poor accuracy fix (> 65m) must be ignored
      final recordedBad = tracker.recordSample(
        LocationSample(
          latitude: 49.8600,
          longitude: 24.0500,
          altitude: 400.0,
          speedMps: 25.0,
          accuracyMeters: 120.0,
          timestamp: t0.add(const Duration(seconds: 45)),
        ),
      );
      expect(recordedBad, isFalse);

      // Step 4: descent to 280.0 m (-4.0 m from 284.0 baseline) then climb to 286.0 m (+6.0 m)
      for (var i = 0; i < 20; i++) {
        tracker.tickSecond();
      }
      tracker.recordSample(
        LocationSample(
          latitude: 49.8427,
          longitude: 24.0297,
          altitude: 280.0,
          speedMps: 5.5,
          accuracyMeters: 8.0,
          timestamp: t0.add(const Duration(seconds: 60)),
        ),
      );
      for (var i = 0; i < 20; i++) {
        tracker.tickSecond();
      }
      tracker.recordSample(
        LocationSample(
          latitude: 49.8437,
          longitude: 24.0297,
          altitude: 286.0,
          speedMps: 6.0,
          accuracyMeters: 8.0,
          timestamp: t0.add(const Duration(seconds: 80)),
        ),
      );

      final summary = tracker.stop(
        endedAt: t0.add(const Duration(seconds: 80)),
      );

      expect(summary.elapsedSeconds, 80);
      expect(summary.durationMinutes, 1); // 80s rounds to 1 min (not 2)
      expect(summary.distanceMeters, closeTo(444.8, 5.0));
      expect(summary.distanceKm, closeTo(0.44, 0.02));

      // Avg speed calculated from exact 80s: ~0.4448 km / (80 / 3600 h) = ~20.0 km/h
      expect(summary.avgSpeedKmh, closeTo(20.0, 0.5));
      expect(summary.maxSpeedKmh, closeTo(32.4, 0.1));
      // Climb +4.0 m (280 -> 284) + +6.0 m (280 -> 286) = 10 m
      expect(summary.elevationGainM, 10);
      expect(summary.routePoints.length, 5);
    });

    test('filters stationary jitter and initial zero-to-real altitude lock jump', () {
      final tracker = RideMetricsTracker();
      final t0 = DateTime(2026, 12, 12, 11, 0, 0);
      tracker.start(
        initialPoint: const LatLng(49.8397, 24.0297),
        initialAltitude: 0.0, // barometer/GPS altitude not ready yet
        initialSampleTimestamp: t0,
        timestamp: t0,
      );

      // Sub-meter jitter -> ignored
      final jitter = tracker.recordSample(
        LocationSample(
          latitude: 49.839705,
          longitude: 24.029705,
          altitude: 285.0,
          accuracyMeters: 10.0,
          timestamp: t0.add(const Duration(seconds: 2)),
        ),
      );
      expect(jitter, isFalse);

      // Move 50m north with real altitude 285.0 -> baseline initialized cleanly, +0m climb
      tracker.tickSecond();
      tracker.recordSample(
        LocationSample(
          latitude: 49.8402,
          longitude: 24.0297,
          altitude: 285.0,
          accuracyMeters: 10.0,
          timestamp: t0.add(const Duration(seconds: 10)),
        ),
      );
      expect(tracker.elevationGainM, 0);

      // Move another 50m with +5m real climb -> 5m elevation gain
      tracker.recordSample(
        LocationSample(
          latitude: 49.8407,
          longitude: 24.0297,
          altitude: 290.0,
          accuracyMeters: 10.0,
          timestamp: t0.add(const Duration(seconds: 20)),
        ),
      );
      expect(tracker.elevationGainM, 5);
    });
  });

  group('RideLocationResolver', () {
    test('extracts concise street + city from Nominatim payload', () {
      final label = RideLocationResolver.parseNominatimDisplayName({
        'address': {
          'road': 'вул. Степана Бандери',
          'suburb': 'Галицький район',
          'city': 'Львів',
        },
        'display_name': 'вул. Степана Бандери, Львів, Україна',
      });

      expect(label, 'вул. Степана Бандери, Львів');
    });

    test('falls back to display_name prefix and formats coordinates cleanly', () {
      final fallbackLabel = RideLocationResolver.parseNominatimDisplayName({
        'display_name': 'Stryiskyi Park, Lviv, Lviv Oblast, Ukraine',
      });
      expect(fallbackLabel, 'Stryiskyi Park, Lviv');
      expect(
        RideLocationResolver.formatCoordinates(49.83974, 24.02971),
        '49.8397, 24.0297',
      );
    });
  });

  group('TripFormSheet field locking', () {
    testWidgets('locks location, distance, duration, avg speed, and elevation when adding a trip',
        (WidgetTester tester) async {
      final startTime = DateTime(2026, 12, 12, 9, 0, 0);
      final endTime = DateTime(2026, 12, 12, 9, 15, 0);

      await tester.pumpWidget(
        _wrapTestApp(
          TripFormSheet(
            initialBikeName: 'Trek Marlin 7',
            initialLocation: 'Стрийський парк, Львів',
            initialDurationMinutes: 15,
            initialDistanceKm: 4.52,
            initialAvgSpeedKmh: 18.1,
            initialMaxSpeedKmh: 29.4,
            initialElevationGainM: 64,
            initialStartedAt: startTime,
            initialEndedAt: endTime,
            recordedDurationLabel: '15:00',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify auto-calculated values are displayed accurately (no hardcoded 24.5 / 22.0 / 290)
      expect(find.text('Стрийський парк, Львів'), findsOneWidget);
      expect(find.text('4.52'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.text('18.1'), findsOneWidget);
      expect(find.text('64'), findsOneWidget);

      // Verify lock icons shown on the 5 locked fields
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(5));

      final textFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(textFields.length, 7);
      // 0: Title (editable)
      expect(textFields[0].readOnly, isFalse);
      // 1..5: Location, Distance, Duration, Avg Speed, Elevation (locked)
      expect(textFields[1].readOnly, isTrue);
      expect(textFields[2].readOnly, isTrue);
      expect(textFields[3].readOnly, isTrue);
      expect(textFields[4].readOnly, isTrue);
      expect(textFields[5].readOnly, isTrue);
      // 6: Notes (editable)
      expect(textFields[6].readOnly, isFalse);

      // Attempting enterText on locked fields must not alter them
      await tester.enterText(find.byType(TextFormField).at(1), 'Hacked Place');
      await tester.enterText(find.byType(TextFormField).at(2), '999');
      await tester.enterText(find.byType(TextFormField).at(3), '999');
      await tester.enterText(find.byType(TextFormField).at(4), '999');
      await tester.enterText(find.byType(TextFormField).at(5), '999');
      await tester.pump();

      expect(find.text('Hacked Place'), findsNothing);
      expect(find.text('999'), findsNothing);
      expect(find.text('Стрийський парк, Львів'), findsOneWidget);

      // Title and Notes remain editable and Save persists exact calculated metrics
      await tester.enterText(find.byType(TextFormField).at(0), 'Lviv Morning');
      await tester.enterText(find.byType(TextFormField).at(6), 'Felt fast');
      await tester.ensureVisible(find.text('Save Trip'));
      await tester.tap(find.text('Save Trip'));
      await tester.pumpAndSettle();

      final saved = BikeDiaryStore.instance.trips.first;
      expect(saved.title, 'Lviv Morning');
      expect(saved.location, 'Стрийський парк, Львів');
      expect(saved.distanceKm, closeTo(4.52, 0.001));
      expect(saved.durationMinutes, 15);
      expect(saved.avgSpeedKmh, closeTo(18.1, 0.01));
      expect(saved.maxSpeedKmh, closeTo(29.4, 0.01));
      expect(saved.elevationGainM, 64);
      expect(saved.startedAt, startTime);
      expect(saved.endedAt, endTime);
      expect(saved.notes, 'Felt fast');
    });

    testWidgets('keeps metrics editable when modifying an existing trip',
        (WidgetTester tester) async {
      final existing = BikeDiaryStore.instance.trips.first;
      await tester.pumpWidget(_wrapTestApp(TripFormSheet(existingTrip: existing)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
      final textFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      for (final tf in textFields) {
        expect(tf.readOnly, isFalse);
      }
    });
  });

  group('TripRouteMapPreview & diary thumbnails', () {
    testWidgets('fits entire multi-point route inside viewport bounds',
        (WidgetTester tester) async {
      final t0 = DateTime(2026, 12, 12, 9, 0, 0);
      final route = [
        RoutePoint(lat: 49.8350, lng: 24.0200, timestamp: t0),
        RoutePoint(
          lat: 49.8520,
          lng: 24.0350,
          timestamp: t0.add(const Duration(minutes: 5)),
        ),
        RoutePoint(
          lat: 49.8410,
          lng: 24.0620,
          timestamp: t0.add(const Duration(minutes: 12)),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 106,
                height: 112,
                child: TripRouteMapPreview(
                  routePoints: route,
                  boundsPadding: const EdgeInsets.all(14),
                  fallback: const Text('fallback'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(PolylineLayer), findsOneWidget);
      expect(find.text('fallback'), findsNothing);

      final camera = MapCamera.of(tester.element(find.byType(TileLayer)));
      for (final point in route) {
        expect(
          camera.visibleBounds.contains(LatLng(point.lat, point.lng)),
          isTrue,
        );
      }
    });

    testWidgets('renders centered map for single-point trip and fallback when empty',
        (WidgetTester tester) async {
      final singlePoint = [
        RoutePoint(
          lat: 49.8397,
          lng: 24.0297,
          timestamp: DateTime(2026, 12, 12, 9, 0),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: TripRouteMapPreview(
                routePoints: singlePoint,
                fallback: const Text('fallback'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(PolylineLayer), findsNothing);
      final camera = MapCamera.of(tester.element(find.byType(TileLayer)));
      expect(camera.center.latitude, closeTo(49.8397, 0.0001));
      expect(camera.center.longitude, closeTo(24.0297, 0.0001));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TripRouteMapPreview(
              routePoints: [],
              fallback: Text('fallback'),
            ),
          ),
        ),
      );
      expect(find.text('fallback'), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
    });

    testWidgets('RideDiaryScreen and TripDetailsScreen render real map preview for saved route',
        (WidgetTester tester) async {
      final t0 = DateTime(2026, 12, 12, 10, 0);
      final routeTrip = TripModel(
        id: 'trip-route-test',
        title: 'Mapped Loop',
        location: 'Lviv Center',
        date: t0,
        startedAt: t0,
        endedAt: t0.add(const Duration(minutes: 20)),
        dateTimeLabel: 'Just now',
        bikeName: 'Trek Marlin 7',
        distanceKm: 4.2,
        durationMinutes: 20,
        avgSpeedKmh: 12.6,
        maxSpeedKmh: 24.0,
        elevationGainM: 45,
        routePoints: [
          RoutePoint(lat: 49.8397, lng: 24.0297, timestamp: t0),
          RoutePoint(
            lat: 49.8510,
            lng: 24.0410,
            timestamp: t0.add(const Duration(minutes: 10)),
          ),
        ],
        notes: 'Route thumbnail check',
        accentColor: Colors.green,
      );
      BikeDiaryStore.instance.insertTrip(routeTrip);

      await tester.pumpWidget(_wrapTestApp(const RideDiaryScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Mapped Loop'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);

      await tester.pumpWidget(
        _wrapTestApp(const TripDetailsScreen(tripId: 'trip-route-test')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(PolylineLayer), findsOneWidget);
      expect(find.text('No photos or videos added yet'), findsOneWidget);
      expect(find.byIcon(Icons.pause_rounded), findsNothing);
    });
  });

  group('Active bike Without bike option', () {
    test('BikeDiaryStore clears activeBike and skips mileage updates when Without bike is selected', () {
      final store = BikeDiaryStore.instance;
      final initialMileages = store.bikes.map((b) => b.mileageKm).toList();

      store.setActiveBike(BikeDiaryStore.noActiveBikeId);
      expect(store.activeBike, isNull);
      expect(store.bikes.every((b) => !b.isActive), isTrue);

      final updated = store.applyTripDistance(
        bikeId: '',
        bikeName: BikeDiaryStore.noBikeName,
        distanceDeltaKm: 12.5,
      );
      expect(updated, isNull);
      expect(store.bikes.map((b) => b.mileageKm).toList(), initialMileages);
    });

    testWidgets('HomeScreen allows selecting Without bike and records trips without altering bike mileage',
        (WidgetTester tester) async {
      final initialTrekMileage = BikeDiaryStore.instance.bikes.first.mileageKm;
      await tester.pumpWidget(_wrapTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Trek Marlin 7'), findsOneWidget);
      await tester.tap(find.text('ACTIVE BIKE'));
      await tester.pumpAndSettle();

      expect(find.text('Select Active Bike'), findsOneWidget);
      expect(find.text('Without bike'), findsOneWidget);
      await tester.ensureVisible(find.text('Without bike'));
      await tester.tap(find.text('Without bike'));
      await tester.pumpAndSettle();

      expect(BikeDiaryStore.instance.activeBike, isNull);
      expect(find.text('Without bike'), findsOneWidget);

      await tester.tap(find.text('Start Tracking'));
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Stop Tracking'));
      await tester.pumpAndSettle();

      expect(find.text('Save Recorded Trip'), findsOneWidget);
      expect(find.text('Without bike'), findsWidgets);

      await tester.enterText(find.byType(TextFormField).at(0), 'Evening Walk');
      await tester.ensureVisible(find.text('Save Trip'));
      await tester.tap(find.text('Save Trip'));
      await tester.pumpAndSettle();

      final saved = BikeDiaryStore.instance.trips.first;
      expect(saved.title, 'Evening Walk');
      expect(saved.bikeId, isEmpty);
      expect(saved.bikeName, BikeDiaryStore.noBikeName);
      expect(BikeDiaryStore.instance.bikes.first.mileageKm, initialTrekMileage);
    });
  });

  group('Trip photos & videos upload during creation', () {
    test('MediaStorageProvider detects video extensions and sets content types', () async {
      final repo = _RecordingStorageRepository();
      final storage = MediaStorageProvider(
        storageRepository: repo,
        userId: 'rider-1',
      );

      final photoUrl = await storage.uploadTripMedia(
        tripId: 't-1',
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'snapshot.png',
        isVideo: false,
      );
      final videoUrl = await storage.uploadTripMedia(
        tripId: 't-1',
        bytes: Uint8List.fromList([4, 5, 6]),
        fileName: 'clip_without_ext',
        isVideo: true,
      );
      final movUrl = await storage.uploadTripMedia(
        tripId: 't-1',
        bytes: Uint8List.fromList([7, 8, 9]),
        fileName: 'trail.MOV',
      );

      expect(photoUrl, endsWith('.png'));
      expect(videoUrl, endsWith('.mp4'));
      expect(movUrl, endsWith('.mov'));
      expect(repo.uploadedContentTypes, [
        'image/png',
        'video/mp4',
        'video/quicktime',
      ]);
      expect(MediaStorageProvider.isVideoUrlOrPath(photoUrl!), isFalse);
      expect(MediaStorageProvider.isVideoUrlOrPath(videoUrl!), isTrue);
      expect(MediaStorageProvider.isVideoUrlOrPath('$movUrl?token=abc'), isTrue);
    });

    testWidgets('TripFormSheet uploads photo and video on creation and saves mediaUrls',
        (WidgetTester tester) async {
      final tempDir = Directory.systemTemp.createTempSync('bike_media_test');
      final photoFile = File('${tempDir.path}/ride_photo.jpg')
        ..writeAsBytesSync([1, 2, 3]);
      final videoFile = File('${tempDir.path}/ride_video.mp4')
        ..writeAsBytesSync([4, 5, 6]);
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final repo = _RecordingStorageRepository();
      final storage = MediaStorageProvider(
        storageRepository: repo,
        userId: 'rider-1',
      );
      var pickIndex = 0;
      final selections = [
        PickedMedia(file: XFile(photoFile.path), isVideo: false),
        PickedMedia(file: XFile(videoFile.path), isVideo: true),
      ];

      await tester.pumpWidget(
        _wrapTestApp(
          Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () {
                TripFormSheet.show(
                  ctx,
                  initialBikeName: 'Trek Marlin 7',
                  initialLocation: 'Lviv',
                  initialDurationMinutes: 10,
                  initialDistanceKm: 2.5,
                  initialAvgSpeedKmh: 15.0,
                  initialElevationGainM: 30,
                  mediaPicker: (_) async => selections[pickIndex++],
                );
              },
              child: const Text('Open Form'),
            ),
          ),
          mediaStorageProvider: storage,
        ),
      );
      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();

      expect(find.text('PHOTOS & VIDEOS'), findsOneWidget);

      await tester.ensureVisible(find.text('+ Add'));
      await tester.tap(find.text('+ Add'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Add'));
      await tester.pumpAndSettle();

      expect(repo.uploadedContentTypes, ['image/jpeg', 'video/mp4']);
      expect(find.text('VIDEO'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'Media Ride');
      await tester.ensureVisible(find.text('Save Trip'));
      await tester.tap(find.text('Save Trip'));
      await tester.pumpAndSettle();

      final saved = BikeDiaryStore.instance.trips.first;
      expect(saved.title, 'Media Ride');
      expect(saved.mediaUrls.length, 2);
      expect(saved.mediaUrls[0], endsWith('.jpg'));
      expect(saved.mediaUrls[1], endsWith('.mp4'));

      // Verify TripDetailsScreen renders the uploaded photo and video cleanly
      await tester.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: _wrapTestApp(
            TripDetailsScreen(tripId: saved.id),
            mediaStorageProvider: storage,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('VIDEO'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });
  });

  group('Combined Marker Visibility & Access Filter', () {
    testWidgets('allows combining display mode and public/private marker filter',
        (WidgetTester tester) async {
      BikeDiaryStore.instance.addMarker(
        title: 'Secret Spring',
        type: MapMarkerType.water,
        xFraction: 0.4,
        yFraction: 0.4,
        latitude: 47.641,
        longitude: -122.339,
        distanceKm: 0.4,
        visibility: MarkerVisibility.private,
      );

      await tester.pumpWidget(_wrapTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      // Default: Show All + All Markers -> sees both public ('Water station') & private ('Secret Spring')
      expect(find.textContaining('Water station'), findsOneWidget);
      expect(find.textContaining('Secret Spring'), findsOneWidget);
      expect(find.text('Add Marker'), findsOneWidget);

      // Combine Show All + Private Markers
      await tester.tap(find.byIcon(Icons.layers_rounded));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Private Markers'));
      await tester.tap(find.text('Private Markers'));
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Water station'), findsNothing);
      expect(find.textContaining('Secret Spring'), findsOneWidget);
      expect(find.text('Add Marker'), findsOneWidget);

      // Combine Markers Only + Public Markers in a single open sheet session
      await tester.tap(find.byIcon(Icons.layers_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Markers Only'));
      await tester.pump();
      await tester.ensureVisible(find.text('Public Markers'));
      await tester.tap(find.text('Public Markers'));
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Chips & Add Marker hidden ('Markers Only'), only public pins on map
      expect(find.text('Add Marker'), findsNothing);
      expect(find.textContaining('Secret Spring'), findsNothing);
      expect(find.byIcon(Icons.water_drop_rounded), findsOneWidget);
      expect(find.byIcon(Icons.build_rounded), findsOneWidget);
    });
  });

  group('TripMediaThumbnailTile & video dialog sizing', () {
    testWidgets('opens Ride Video dialog cleanly on compact viewport without overflow',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(411, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final t0 = DateTime(2026, 12, 12, 10, 0);
      BikeDiaryStore.instance.insertTrip(
        TripModel(
          id: 'trip-video-ui',
          title: 'Trail Clip',
          location: 'Lviv',
          date: t0,
          dateTimeLabel: 'Just now',
          bikeName: 'Trek Marlin 7',
          distanceKm: 1.2,
          durationMinutes: 5,
          avgSpeedKmh: 14.4,
          maxSpeedKmh: 22.0,
          elevationGainM: 12,
          mediaUrls: const ['https://demo.supabase.co/storage/v1/object/public/images/clip.mp4'],
          notes: '',
          accentColor: Colors.green,
        ),
      );

      await tester.pumpWidget(
        _wrapTestApp(const TripDetailsScreen(tripId: 'trip-video-ui')),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('VIDEO'));
      await tester.tap(find.text('VIDEO'));
      await tester.pumpAndSettle();

      expect(find.text('Ride Video'), findsOneWidget);
      expect(find.text('Unable to play video'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Hybrid offline mode for trips and media', () {
    test('copies media to app folder offline, queues in LocalStorageService, and syncs to cloud & Firestore once online',
        () async {
      final tempRoot = Directory.systemTemp.createTempSync('hybrid_offline');
      final appDocsDir = Directory('${tempRoot.path}/app_docs')..createSync();
      final cameraPhoto = File('${tempRoot.path}/temp_photo.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);
      addTearDown(() {
        if (tempRoot.existsSync()) {
          tempRoot.deleteSync(recursive: true);
        }
      });

      var isOnline = false;
      final offlineService = OfflineMediaService(
        directoryProvider: () async => appDocsDir,
        connectivityCheck: () async => isOnline,
      );
      final storageRepo = _RecordingStorageRepository();
      final tripsRepo = _InMemoryTripsRepository();

      final mediaProvider = MediaStorageProvider(
        storageRepository: storageRepo,
        offlineMediaService: offlineService,
        userId: 'uid-offline-1',
      );
      final diaryProvider = BikeDiaryProvider(
        tripsRepository: tripsRepo,
        storageRepository: storageRepo,
        offlineMediaService: offlineService,
        userId: 'uid-offline-1',
        enableRealtimeSync: false,
      );

      // 1. Offline: picking photo copies it into app_docs/offline_trip_media & queues it
      final savedLocalPath = await mediaProvider.uploadTripMedia(
        tripId: 'trip-mountain-1',
        file: cameraPhoto,
        isVideo: false,
      );
      expect(savedLocalPath, isNotNull);
      expect(mediaProvider.lastUploadWasOffline, isTrue);
      expect(savedLocalPath!, contains('offline_trip_media'));
      expect(File(savedLocalPath).existsSync(), isTrue);
      expect(storageRepo.uploadedPaths, isEmpty);
      expect(LocalStorageService.instance.getPendingMediaQueue().length, 1);

      // 2. Offline: saving trip persists locally & queues Firestore push without blocking
      final createdTrip = await diaryProvider.addTrip(
        tripId: 'trip-mountain-1',
        title: 'Carpathian Trail',
        location: 'Hoverla',
        bikeName: 'Trek Marlin 7',
        distanceKm: 14.3,
        durationMinutes: 65,
        avgSpeedKmh: 13.2,
        maxSpeedKmh: 28.0,
        elevationGainM: 420,
        notes: 'No signal at summit',
        mediaUrls: [savedLocalPath],
      );
      expect(createdTrip, isNotNull);
      expect(diaryProvider.hasPendingSync, isTrue);
      expect(diaryProvider.pendingMediaCount, 1);
      expect(diaryProvider.pendingTripCount, 1);
      expect(tripsRepo.savedTrips, isEmpty);
      expect(
        LocalStorageService.instance.getCachedTrips()?.any(
              (t) => t.id == 'trip-mountain-1',
            ),
        isTrue,
      );

      // 3. Reconnect: sync uploads local file to Supabase, updates URL in Firestore, cleans temp file
      isOnline = true;
      final syncedAll = await diaryProvider.syncPendingOfflineData();
      expect(syncedAll, isTrue);
      expect(diaryProvider.hasPendingSync, isFalse);
      expect(storageRepo.uploadedPaths.length, 1);
      expect(tripsRepo.savedTrips.length, 1);

      final cloudTrip = tripsRepo.savedTrips.first;
      expect(cloudTrip.id, 'trip-mountain-1');
      expect(cloudTrip.mediaUrls.length, 1);
      expect(cloudTrip.mediaUrls.first, startsWith('https://demo.supabase.co/'));
      expect(File(savedLocalPath).existsSync(), isFalse);
      expect(LocalStorageService.instance.getPendingMediaQueue(), isEmpty);
      expect(LocalStorageService.instance.getPendingTripIds(), isEmpty);
    });

    testWidgets('shows local offline photo badge and sync banner in RideDiaryScreen & TripDetailsScreen',
        (WidgetTester tester) async {
      final tempRoot = Directory.systemTemp.createTempSync('hybrid_ui');
      final appDocsDir = Directory('${tempRoot.path}/app_docs')..createSync();
      // Valid 1x1 transparent PNG bytes so Image.file renders cleanly
      final validPng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ]);
      final srcPhoto = File('${tempRoot.path}/shot.png')
        ..writeAsBytesSync(validPng);
      addTearDown(() {
        if (tempRoot.existsSync()) {
          tempRoot.deleteSync(recursive: true);
        }
      });

      var online = false;
      final offlineService = OfflineMediaService(
        directoryProvider: () async => appDocsDir,
        connectivityCheck: () async => online,
      );
      final storageRepo = _RecordingStorageRepository();
      final tripsRepo = _InMemoryTripsRepository();
      final mediaProvider = MediaStorageProvider(
        storageRepository: storageRepo,
        offlineMediaService: offlineService,
        userId: 'uid-ui',
      );
      final diaryProvider = BikeDiaryProvider(
        tripsRepository: tripsRepo,
        storageRepository: storageRepo,
        offlineMediaService: offlineService,
        userId: 'uid-ui',
        enableRealtimeSync: false,
      );

      final localPath = (await mediaProvider.uploadTripMedia(
        tripId: 'trip-ui-off',
        file: srcPhoto,
        isVideo: false,
      ))!;
      await diaryProvider.addTrip(
        tripId: 'trip-ui-off',
        title: 'Offline Gorge Ride',
        location: 'Carpathians',
        bikeName: 'Trek Marlin 7',
        distanceKm: 9.5,
        durationMinutes: 40,
        avgSpeedKmh: 14.2,
        maxSpeedKmh: 26.5,
        elevationGainM: 310,
        notes: 'Saved offline',
        mediaUrls: [localPath],
      );

      await tester.pumpWidget(
        _wrapTestApp(
          const RideDiaryScreen(),
          bikeDiaryProvider: diaryProvider,
          mediaStorageProvider: mediaProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Offline Gorge Ride'), findsOneWidget);
      expect(find.text('Sync'), findsOneWidget);

      await tester.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: _wrapTestApp(
            const TripDetailsScreen(tripId: 'trip-ui-off'),
            bikeDiaryProvider: diaryProvider,
            mediaStorageProvider: mediaProvider,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.cloud_off_rounded), findsWidgets);
      expect(find.text('Sync'), findsOneWidget);

      // Reconnect & tap Sync -> updates Firestore & removes offline badge
      online = true;
      await tester.ensureVisible(find.text('Sync'));
      await tester.tap(find.text('Sync'));
      await tester.pumpAndSettle();

      expect(find.text('Sync'), findsNothing);
      expect(tripsRepo.savedTrips.first.mediaUrls.first, startsWith('https://'));
    });
  });

  group('Measurement units (Meters)', () {
    test('UserProfileModel, LocalStorageService, and ProfileProvider handle metricMeters', () async {
      final createdAt = DateTime(2026, 12, 13, 10, 0);
      final profileModel = UserProfileModel(
        userId: 'u-meters',
        displayName: 'Rider UA',
        email: 'rider@example.com',
        createdAt: createdAt,
        updatedAt: createdAt,
        unitSystem: MeasurementUnitSystem.metricMeters,
      );
      final map = profileModel.toFirestore();
      expect(map['unitSystem'], 'metric_meters');
      expect(map['useMiles'], isFalse);

      final restored = UserProfileModel.fromMap(map, id: 'u-meters');
      expect(restored.unitSystem, MeasurementUnitSystem.metricMeters);
      expect(restored.useMiles, isFalse);

      // Legacy documents without unitSystem fall back cleanly using useMiles
      final legacyMetric = UserProfileModel.fromMap(
        const {'useMiles': false},
        id: 'u-legacy-km',
      );
      expect(legacyMetric.unitSystem, MeasurementUnitSystem.metricKm);
      final legacyImperial = UserProfileModel.fromMap(
        const {'useMiles': true},
        id: 'u-legacy-mi',
      );
      expect(legacyImperial.unitSystem, MeasurementUnitSystem.imperial);

      await LocalStorageService.instance.setUnitSystem(
        MeasurementUnitSystem.metricMeters,
      );
      expect(
        await LocalStorageService.instance.loadUnitSystem(),
        MeasurementUnitSystem.metricMeters,
      );
      expect(await LocalStorageService.instance.loadUseMiles(), isFalse);

      final provider = ProfileProvider();
      await provider.setUnitSystem(MeasurementUnitSystem.metricMeters);
      expect(provider.unitSystem, MeasurementUnitSystem.metricMeters);
      expect(provider.useMeters, isTrue);
      expect(provider.useMiles, isFalse);
      expect(provider.distanceUnit, 'm');
      expect(provider.speedUnit, 'km/h');
      expect(provider.measurementUnitsLabel, 'Metric • m, kg');
      expect(provider.convertDistance(2.5), closeTo(2500.0, 0.001));
      expect(provider.toMetricDistance(2500.0), closeTo(2.5, 0.001));
      expect(provider.formatDistanceValue(0.85), '850');
    });

    testWidgets(
      'SettingsScreen allows picking Metric • m, kg and updates Home, Diary, and Details',
      (WidgetTester tester) async {
        final profileProvider = ProfileProvider();
        final fakeLocationService = _MetersStubLocationService();

        await tester.pumpWidget(
          _wrapTestApp(
            const SettingsScreen(),
            profileProvider: profileProvider,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Metric • km, kg'), findsOneWidget);
        await tester.ensureVisible(find.text('Measurement units'));
        await tester.tap(find.text('Measurement units'));
        await tester.pumpAndSettle();

        expect(find.text('Metric • m, kg'), findsOneWidget);
        expect(find.text('Meters, km/h and kilograms'), findsOneWidget);
        await tester.tap(find.text('Metric • m, kg'));
        await tester.pumpAndSettle();

        expect(find.text('Metric • m, kg'), findsOneWidget);
        expect(profileProvider.unitSystem, MeasurementUnitSystem.metricMeters);

        await tester.pumpWidget(
          KeyedSubtree(
            key: UniqueKey(),
            child: _wrapTestApp(
              HomeScreen(locationService: fakeLocationService),
              profileProvider: profileProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Water station • 800 m'), findsOneWidget);

        await tester.pumpWidget(
          KeyedSubtree(
            key: UniqueKey(),
            child: _wrapTestApp(
              const RideDiaryScreen(),
              profileProvider: profileProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('32600 m'), findsOneWidget);

        await tester.pumpWidget(
          KeyedSubtree(
            key: UniqueKey(),
            child: _wrapTestApp(
              const TripDetailsScreen(tripId: 'trip-1'),
              profileProvider: profileProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('32600 m'), findsOneWidget);
      },
    );
  });
  group('RideMetricsTracker background duration & route sync', () {
    test(
      'syncElapsedSeconds catches up after background pause and preserves curved route',
      () {
        final tracker = RideMetricsTracker();
        final t0 = DateTime(2026, 12, 14, 10, 0, 0);

        tracker.start(
          initialPoint: const LatLng(49.8397, 24.0297),
          initialAltitude: 290.0,
          initialSampleTimestamp: t0,
          timestamp: t0,
        );

        for (var i = 0; i < 5; i++) {
          tracker.tickSecond();
        }
        expect(tracker.elapsedSeconds, 5);

        // Background GPS stream keeps delivering intermediate turns.
        tracker.recordSample(
          LocationSample(
            latitude: 49.8442,
            longitude: 24.0297,
            altitude: 295.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(minutes: 5)),
          ),
        );
        tracker.recordSample(
          LocationSample(
            latitude: 49.8442,
            longitude: 24.0436,
            altitude: 300.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(minutes: 10)),
          ),
        );
        tracker.recordSample(
          LocationSample(
            latitude: 49.8397,
            longitude: 24.0436,
            altitude: 292.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(minutes: 15)),
          ),
        );

        // Wall-clock sync catches up from 5s to 15 min (900s) upon resume.
        tracker.syncElapsedSeconds(now: t0.add(const Duration(minutes: 15)));
        expect(tracker.elapsedSeconds, 900);
        expect(tracker.durationMinutes, 15);
        expect(tracker.polylinePoints.length, 4);
        expect(tracker.distanceKm, closeTo(2.0, 0.15));
        expect(tracker.avgSpeedKmh, closeTo(8.0, 0.6));

        final summary = tracker.stop(
          endedAt: t0.add(const Duration(minutes: 15)),
        );
        expect(summary.elapsedSeconds, 900);
        expect(summary.routePoints.length, 4);
      },
    );

    test(
      'currentSpeedKmh tracks sensor speed, infers delta speed, ignores spikes, and resets on stop',
      () {
        final tracker = RideMetricsTracker();
        final t0 = DateTime(2026, 12, 14, 12, 0, 0);

        tracker.start(
          initialPoint: const LatLng(49.8397, 24.0297),
          initialSampleTimestamp: t0,
          timestamp: t0,
        );
        expect(tracker.currentSpeedKmh, 0.0);

        // Sensor speed 6.0 m/s -> 21.6 km/h
        tracker.recordSample(
          LocationSample(
            latitude: 49.8403,
            longitude: 24.0297,
            speedMps: 6.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(seconds: 10)),
          ),
        );
        expect(tracker.currentSpeedKmh, closeTo(21.6, 0.1));

        // GPS spike (>35 m/s) does not corrupt currentSpeedKmh
        tracker.recordSample(
          LocationSample(
            latitude: 49.8409,
            longitude: 24.0297,
            speedMps: 80.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(seconds: 20)),
          ),
        );
        expect(tracker.currentSpeedKmh, closeTo(21.6, 0.1));

        // Movement sample without sensor speed infers speed (~55.6 m / 10 s = 5.56 m/s ≈ 20.0 km/h)
        tracker.recordSample(
          LocationSample(
            latitude: 49.8414,
            longitude: 24.0297,
            speedMps: 0.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(seconds: 30)),
          ),
        );
        expect(tracker.currentSpeedKmh, closeTo(20.0, 1.5));

        // Stationary fix drops current speed back to 0.0 km/h
        tracker.recordSample(
          LocationSample(
            latitude: 49.8414,
            longitude: 24.0297,
            speedMps: 0.0,
            accuracyMeters: 8.0,
            timestamp: t0.add(const Duration(seconds: 40)),
          ),
        );
        expect(tracker.currentSpeedKmh, 0.0);
      },
    );
  });
}

class _MetersStubLocationService implements LocationService {
  @override
  Future<LocationAccessStatus> ensurePermission({
    bool requestIfDenied = true,
  }) async =>
      LocationAccessStatus.granted;

  @override
  Future<LocationSample?> getCurrentPosition({
    GpsPrecision precision = GpsPrecision.highAccuracy,
  }) async =>
      null;

  @override
  Future<LocationSample?> getLastKnownPosition() async => null;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Stream<LocationSample> watchPosition({
    int distanceFilterMeters = 2,
    GpsPrecision precision = GpsPrecision.highAccuracy,
    BackgroundLocationConfig? backgroundConfig,
  }) =>
      const Stream<LocationSample>.empty();
}
