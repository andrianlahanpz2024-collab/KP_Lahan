import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lab_3/config/app_config.dart';
import 'package:lab_3/core/widgets/bike_image_display.dart';
import 'package:lab_3/main.dart';
import 'package:lab_3/models/bike_diary_models.dart';
import 'package:lab_3/providers/auth_provider.dart';
import 'package:lab_3/providers/bike_diary_provider.dart';
import 'package:lab_3/providers/garage_provider.dart';
import 'package:lab_3/providers/media_storage_provider.dart';
import 'package:lab_3/providers/profile_provider.dart';
import 'package:lab_3/repositories/auth_repository.dart';
import 'package:lab_3/repositories/bike_diary_store.dart';
import 'package:lab_3/services/local_storage_service.dart';
import 'package:lab_3/services/location_service.dart';
import 'package:lab_3/screens/auth/login_screen.dart';
import 'package:lab_3/screens/auth/register_screen.dart';
import 'package:lab_3/screens/diary/ride_diary_screen.dart';
import 'package:lab_3/screens/diary/trip_details_screen.dart';
import 'package:lab_3/screens/diary/trip_form_sheet.dart';
import 'package:lab_3/screens/garage/add_bike_screen.dart';
import 'package:lab_3/screens/garage/bike_health_screen.dart';
import 'package:lab_3/screens/garage/component_service_limit_sheet.dart';
import 'package:lab_3/screens/garage/edit_bike_screen.dart';
import 'package:lab_3/screens/garage/garage_screen.dart';
import 'package:lab_3/screens/garage/new_maintenance_entry_screen.dart';
import 'package:lab_3/screens/garage/service_log_screen.dart';
import 'package:lab_3/screens/garage/tracked_components_sheet.dart';
import 'package:lab_3/screens/home/home_screen.dart';
import 'package:lab_3/screens/settings/change_password_screen.dart';
import 'package:lab_3/screens/settings/edit_profile_screen.dart';
import 'package:lab_3/screens/settings/settings_screen.dart';

class _FakeLocationService implements LocationService {
  final LocationSample? initialPosition;
  final Stream<LocationSample> positionStream;
  GpsPrecision? lastWatchPrecision;
  int? lastWatchDistanceFilterMeters;
  BackgroundLocationConfig? lastBackgroundConfig;
  final List<BackgroundLocationConfig?> watchBackgroundHistory = [];
  GpsPrecision? lastCurrentPrecision;
  int getCurrentPositionCallCount = 0;
  LocationSample? currentPositionOverride;

  _FakeLocationService({
    required this.initialPosition,
    required this.positionStream,
  });

  @override
  Future<LocationAccessStatus> ensurePermission({
    bool requestIfDenied = true,
  }) async => LocationAccessStatus.granted;

  @override
  Future<LocationSample?> getLastKnownPosition() async => initialPosition;

  @override
  Future<LocationSample?> getCurrentPosition({
    GpsPrecision precision = GpsPrecision.highAccuracy,
  }) async {
    getCurrentPositionCallCount += 1;
    lastCurrentPrecision = precision;
    return currentPositionOverride ?? initialPosition;
  }

  @override
  Stream<LocationSample> watchPosition({
    int distanceFilterMeters = 2,
    GpsPrecision precision = GpsPrecision.highAccuracy,
    BackgroundLocationConfig? backgroundConfig,
  }) {
    lastWatchDistanceFilterMeters = distanceFilterMeters;
    lastWatchPrecision = precision;
    lastBackgroundConfig = backgroundConfig;
    watchBackgroundHistory.add(backgroundConfig);
    return positionStream;
  }

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;
}

class _FakeAuthRepository extends AuthRepository {
  bool signedIn = false;
  String? email;
  String? displayName;
  String? photoUrl;

  @override
  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    signedIn = true;
    this.email = email;
    this.displayName = displayName;
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    signedIn = true;
    this.email = email;
  }

  @override
  Future<bool> signInWithGoogle() async {
    signedIn = true;
    email = 'google.rider@example.com';
    displayName = 'Google Rider';
    return true;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> updateProfile({String? displayName, String? photoUrl}) async {
    if (displayName != null) this.displayName = displayName;
    if (photoUrl != null) this.photoUrl = photoUrl;
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> signOut() async {
    signedIn = false;
  }
}

Widget wrapWithProviders(
  Widget home, {
  AuthProvider? authProvider,
  ProfileProvider? profileProvider,
  GarageProvider? garageProvider,
  BikeDiaryProvider? bikeDiaryProvider,
  MediaStorageProvider? mediaStorageProvider,
  Map<String, WidgetBuilder>? routes,
}) {
  return MultiProvider(
    providers: [
      authProvider != null
          ? ChangeNotifierProvider<AuthProvider>.value(value: authProvider)
          : ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
      profileProvider != null
          ? ChangeNotifierProvider<ProfileProvider>.value(
              value: profileProvider,
            )
          : ChangeNotifierProvider<ProfileProvider>(
              create: (_) => ProfileProvider(),
            ),
      garageProvider != null
          ? ChangeNotifierProvider<GarageProvider>.value(value: garageProvider)
          : ChangeNotifierProvider<GarageProvider>(
              create: (_) => GarageProvider(),
            ),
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
    child: MaterialApp(
      home: home,
      routes: routes ?? const {},
    ),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.init();
    BikeDiaryStore.instance.resetToInitialData();
  });

  testWidgets('App renders login screen with title', (WidgetTester tester) async {
    await tester.pumpWidget(const BikeDiaryApp());
    expect(find.text('Bike Diary'), findsWidgets);
    expect(find.text('Sign In'), findsWidgets);
  });

  testWidgets('AuthProvider manages registration and login flows (3.1)',
      (WidgetTester tester) async {
    final fakeRepo = _FakeAuthRepository();
    final authProvider = AuthProvider(authRepository: fakeRepo);
    final profileProvider = ProfileProvider(authRepository: fakeRepo);

    // Реєстрація
    await tester.pumpWidget(
      wrapWithProviders(
        const RegisterScreen(),
        authProvider: authProvider,
        profileProvider: profileProvider,
        routes: {'/home': (_) => const HomeScreen()},
      ),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Olena Koval');
    await tester.enterText(
      find.byType(TextField).at(1),
      'olena@example.com',
    );
    await tester.enterText(find.byType(TextField).at(2), 'secret123');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(authProvider.isAuthenticated, isTrue);
    expect(authProvider.lastDisplayName, 'Olena Koval');
    expect(authProvider.lastEmail, 'olena@example.com');
    expect(profileProvider.displayName, 'Olena Koval');
    expect(profileProvider.email, 'olena@example.com');
    expect(find.text('Start Tracking'), findsOneWidget);

    // Вихід і повторний вхід через LoginScreen
    await authProvider.signOut();
    expect(authProvider.isAuthenticated, isFalse);

    await tester.pumpWidget(
      KeyedSubtree(
        key: const ValueKey('login-flow'),
        child: wrapWithProviders(
          const LoginScreen(),
          authProvider: authProvider,
          profileProvider: profileProvider,
          routes: {'/home': (_) => const HomeScreen()},
        ),
      ),
    );
    await tester.enterText(
      find.byType(TextField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(authProvider.isAuthenticated, isTrue);
    expect(authProvider.lastEmail, 'alex@example.com');
    expect(find.text('Start Tracking'), findsOneWidget);
  });

  testWidgets('GarageScreen supports Sliver list, filtering, sorting, Bike CRUD and SharedPreferences persistence',
      (WidgetTester tester) async {
    final garageProvider = GarageProvider();
    await tester.pumpWidget(
      wrapWithProviders(
        const GarageScreen(),
        garageProvider: garageProvider,
      ),
    );
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.text('My Bikes'), findsOneWidget);
    expect(find.text('Trek Marlin 7'), findsOneWidget);
    expect(find.text('ACTIVE'), findsOneWidget);
    expect(find.text('READY TO RIDE'), findsOneWidget);
    expect(find.text('Cannondale Topstone'), findsOneWidget);
    expect(find.text('NEEDS ATTENTION'), findsOneWidget);

    // Перевірка стану завантаження списку через GarageProvider (3.3)
    final loadFuture = garageProvider.loadGarageData(
      delay: const Duration(milliseconds: 50),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 60));
    await loadFuture;
    await tester.pumpAndSettle();
    expect(find.text('Trek Marlin 7'), findsOneWidget);

    // Фільтрація по категорії Gravel
    await tester.tap(find.text('Gravel').first);
    await tester.pump();
    expect(find.text('Cannondale Topstone'), findsOneWidget);
    expect(find.text('Trek Marlin 7'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pump();

    // Сортування
    await tester.tap(find.text('Sort: Active'));
    await tester.pump();
    expect(find.text('Sort: Mileage'), findsOneWidget);

    // Створення нового велосипеда (Create Bike) і перевірка збереження в SharedPreferences
    await tester.tap(find.text('Add Bike'));
    await tester.pumpAndSettle();
    expect(find.text('Add New Bicycle'), findsOneWidget);

    final brandField = find.byType(TextField).at(0);
    final modelField = find.byType(TextField).at(1);
    await tester.enterText(brandField, 'Specialized');
    await tester.enterText(modelField, 'Chisel');
    await tester.tap(find.text('Save Bicycle & Components'));
    await tester.pumpAndSettle();

    final savedBikes = await LocalStorageService.instance.loadBikes();
    expect(savedBikes?.any((b) => b.fullName == 'Specialized Chisel'), isTrue);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Specialized Chisel'), findsOneWidget);

    // Редагування (включно з описом) та видалення велосипеда
    await tester.tap(find.text('Specialized Chisel'));
    await tester.pumpAndSettle();
    expect(find.text('Bike Health & Specs'), findsOneWidget);

    await tester.tap(find.text('Edit Bike'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Specialized Epic');
    await tester.enterText(
      find.byType(TextField).at(3),
      'Upgraded carbon cockpit.',
    );
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Specialized Epic — Hardtail MTB'), findsOneWidget);
    expect(find.text('Upgraded carbon cockpit.'), findsOneWidget);

    await tester.tap(find.text('Edit Bike'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Bicycle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('My Bikes'), findsOneWidget);
    expect(find.text('Specialized Epic'), findsNothing);
  });

  testWidgets('BikeHealthScreen and Components CRUD (Tracked & Limit Sheet)',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const BikeHealthScreen()));
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    expect(find.text('5 monitored'), findsNothing);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Reset'), findsAtLeastNWidgets(1));

    // Фільтрація компонентів за статусом (All / Safe / Warning / Critical)
    await tester.ensureVisible(find.byIcon(Icons.filter_list_rounded));
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Filter Components'), findsOneWidget);
    await tester.tap(find.text('Critical').last);
    await tester.pumpAndSettle();
    expect(find.text('Cassette (Rear Cogs)'), findsOneWidget);
    expect(find.text('Drive Chain'), findsNothing);

    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    expect(find.text('Drive Chain'), findsOneWidget);

    // Додавання кастомного компонента через TrackedComponentsSheet
    await tester.ensureVisible(find.text('Add'));
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Tracked Components'), findsOneWidget);

    final addPartFinder = find.ancestor(
      of: find.text('Add Custom Part'),
      matching: find.byWidgetPredicate((w) => w is OutlinedButton),
    );
    expect(tester.widget<OutlinedButton>(addPartFinder).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Dropper Post');
    await tester.pump();
    expect(tester.widget<OutlinedButton>(addPartFinder).onPressed, isNotNull);

    await tester.ensureVisible(addPartFinder);
    await tester.tap(addPartFinder);
    await tester.pump();
    // Поле очистилось і кнопка знову неактивна
    expect(tester.widget<OutlinedButton>(addPartFinder).onPressed, isNull);

    await tester.ensureVisible(find.text('Save & Update List'));
    await tester.tap(find.text('Save & Update List'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Dropper Post'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Dropper Post'), findsOneWidget);

    // Оновлення ліміту компонента через аватарку
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.link_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.link_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('Component Service Limit'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '2500');
    await tester.pump();
    await tester.tap(find.text('Save Limit'));
    await tester.pumpAndSettle();
    expect(find.text('140 / 2,500 km'), findsOneWidget);

    // Натискання Reset веде в New Maintenance Entry і оновлює знос до 100%
    await tester.tap(find.text('Reset').first);
    await tester.pumpAndSettle();
    expect(find.text('New Maintenance Entry'), findsOneWidget);
    await tester.tap(find.text('Save & Reset Wear'));
    await tester.pumpAndSettle();
    expect(find.text('100% health'), findsAtLeastNWidgets(1));
  });

  testWidgets('ServiceLogScreen supports ListView, filter, sort and Service CRUD',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const ServiceLogScreen()));
    expect(find.byType(ListView), findsOneWidget);
    expect(find.text(r'$115.00'), findsOneWidget);
    expect(find.text('Recent service (3)'), findsOneWidget);

    // Фільтрація Lube
    await tester.tap(find.text('Lube'));
    await tester.pump();
    expect(find.text('Recent service (1)'), findsOneWidget);
    expect(find.text('Drive Chain Lube'), findsOneWidget);
    expect(find.text('Brake Pads Replacement'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pump();
    expect(find.text('Recent service (3)'), findsOneWidget);

    // Сортування
    await tester.tap(find.text('Newest'));
    await tester.pump();
    expect(find.text('Oldest'), findsOneWidget);

    // Додавання сервісного запису ($45.00)
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '45.00');
    await tester.pump();
    await tester.tap(find.text('Save & Reset Wear'));
    await tester.pumpAndSettle();
    expect(find.text(r'$160.00'), findsOneWidget);
    expect(find.text('Recent service (4)'), findsOneWidget);

    // Видалення запису з підтвердженням
    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Delete Service Entry?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Recent service (4)'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Recent service (3)'), findsOneWidget);
  });

  testWidgets('ComponentServiceLimitSheet has interactive Reset default button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      wrapWithProviders(
        const Scaffold(body: ComponentServiceLimitSheet()),
      ),
    );
    expect(find.text('Component Service Limit'), findsOneWidget);

    final resetBtn = find.widgetWithText(
      OutlinedButton,
      'Reset to 1,500 km default',
    );
    expect(resetBtn, findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '2200');
    await tester.pump();
    await tester.tap(resetBtn);
    await tester.pump();
    expect(find.text('1,500'), findsOneWidget);
  });

  testWidgets('TrackedComponentsSheet disables Add Custom Part when field is empty',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      wrapWithProviders(
        const Scaffold(body: TrackedComponentsSheet()),
      ),
    );
    final addPartFinder = find.ancestor(
      of: find.text('Add Custom Part'),
      matching: find.byWidgetPredicate((w) => w is OutlinedButton),
    );
    expect(tester.widget<OutlinedButton>(addPartFinder).onPressed, isNull);

    final nameFieldFinder = find.byType(TextField).first;
    await tester.ensureVisible(nameFieldFinder);
    await tester.enterText(nameFieldFinder, 'Pedals');
    await tester.pump();
    expect(tester.widget<OutlinedButton>(addPartFinder).onPressed, isNotNull);

    await tester.enterText(nameFieldFinder, '');
    await tester.pump();
    expect(tester.widget<OutlinedButton>(addPartFinder).onPressed, isNull);
  });

  testWidgets('RideDiaryScreen and TripDetailsScreen support GridView, filter, sort and Trip CRUD',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const RideDiaryScreen()));
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.text('Ride Diary'), findsOneWidget);
    expect(find.text('September 2026 · 3 rides'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('95.5 km · 4h 26m'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('95.5 km · 4h 26m'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ride Diary'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );

    // Фільтрація по велосипеду
    await tester.tap(find.text('Cannondale Topstone'));
    await tester.pump();
    expect(find.text('Cedar River Gravel'), findsOneWidget);
    expect(find.text('Lakeside Sunrise Loop'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pump();

    expect(find.text('Log Trip'), findsNothing);

    // Сортування
    await tester.tap(find.text('Sort: Newest'));
    await tester.pump();
    expect(find.text('Sort: Distance'), findsOneWidget);

    // Перехід у TripDetailsScreen з GridView та редагування поїздки
    await tester.tap(find.text('Discovery Park Spin'));
    await tester.pumpAndSettle();
    expect(find.text('Trip Details'), findsOneWidget);
    expect(find.byType(GridView), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Discovery Bluff Loop',
    );
    await tester.tap(find.text('BICYCLE').last);
    await tester.pumpAndSettle();
    expect(find.text('Select Bicycle'), findsOneWidget);
    await tester.tap(find.text('Cannondale Topstone').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Trip Changes'));
    await tester.tap(find.text('Save Trip Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Discovery Bluff Loop'), findsWidgets);

    // Видалення поїздки (Delete Trip)
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('September 2026 · 2 rides'), findsOneWidget);
    expect(find.text('Discovery Bluff Loop'), findsNothing);
  });

  testWidgets('TripDetailsScreen renders default ride details and GridView stats',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const TripDetailsScreen()));
    expect(find.text('Trip Details'), findsOneWidget);
    expect(find.byType(GridView), findsOneWidget);
    expect(find.text('Lakeside Sunrise Loop'), findsOneWidget);
    expect(find.text('32.6 km'), findsOneWidget);
  });

  testWidgets('NewMaintenanceEntryScreen supports component list and custom work type',
      (WidgetTester tester) async {
    await tester
        .pumpWidget(wrapWithProviders(const NewMaintenanceEntryScreen()));
    expect(find.text('New Maintenance Entry'), findsOneWidget);

    // Вибір компонента через список
    await tester.tap(find.text('SELECT COMPONENT'));
    await tester.pumpAndSettle();
    expect(find.text('Select Component'), findsOneWidget);
    await tester.tap(find.text('Cassette'));
    await tester.pumpAndSettle();
    expect(find.text('Cassette'), findsOneWidget);

    // Стандартні варіанти та інше (Other) з полем введення без кнопки Custom
    expect(find.text('Custom'), findsNothing);
    expect(find.text('Cleaning & Lube'), findsOneWidget);
    expect(find.text('Adjustment'), findsOneWidget);
    expect(find.text('Part Replacement'), findsOneWidget);
    expect(find.text('Complete Overhaul'), findsOneWidget);
    expect(find.text('CUSTOM WORK TYPE'), findsNothing);

    await tester.ensureVisible(find.text('Other'));
    await tester.tap(find.text('Other'));
    await tester.pump();
    expect(find.text('CUSTOM WORK TYPE'), findsOneWidget);

    await tester.tap(find.text('Save & Reset Wear'));
    await tester.pump();
    expect(find.text('Please enter custom work type'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Chain Waxing');
    await tester.pump();
    expect(find.text('Please enter custom work type'), findsNothing);

    await tester.tap(find.text('Save & Reset Wear'));
    await tester.pumpAndSettle();
    expect(
      BikeDiaryStore.instance.allServiceEntries.first.workType,
      'Chain Waxing',
    );
  });

  testWidgets('AddBikeScreen, EditBikeScreen show bike type option lists',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const AddBikeScreen()));
    expect(find.text('Add New Bicycle'), findsOneWidget);
    await tester.tap(find.text('Bike Type'));
    await tester.pumpAndSettle();
    expect(find.text('Select Bike Type'), findsOneWidget);
    await tester.tap(find.text('Gravel'));
    await tester.pumpAndSettle();
    expect(find.text('Gravel'), findsOneWidget);

    await tester.pumpWidget(wrapWithProviders(const EditBikeScreen()));
    expect(find.text('Edit Bike'), findsOneWidget);
    await tester.tap(find.text('BIKE TYPE'));
    await tester.pumpAndSettle();
    expect(find.text('Select Bike Type'), findsOneWidget);
    await tester.tap(find.text('Road'));
    await tester.pumpAndSettle();
    expect(find.text('Road'), findsOneWidget);
  });

  testWidgets('HomeScreen tracks time on Start Tracking and saves trip on stop',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const HomeScreen()));
    expect(find.text('Ready to ride'), findsOneWidget);
    expect(find.text('Start Tracking'), findsOneWidget);
    expect(find.text('Trek Marlin 7'), findsOneWidget);

    await tester.tap(find.text('ACTIVE BIKE'));
    await tester.pumpAndSettle();
    expect(find.text('Select Active Bike'), findsOneWidget);
    await tester.tap(find.text('Cannondale Topstone'));
    await tester.pumpAndSettle();
    expect(find.text('Cannondale Topstone'), findsOneWidget);

    // Запуск таймера поїздки
    await tester.tap(find.text('Start Tracking'));
    await tester.pump();
    expect(find.text('Recording ride'), findsOneWidget);
    expect(find.text('Stop Tracking'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('00:03'), findsOneWidget);

    // Зупинка і пропозиція назвати та зберегти подорож
    await tester.tap(find.text('Stop Tracking'));
    await tester.pumpAndSettle();
    expect(find.text('Save Recorded Trip'), findsOneWidget);
    expect(find.text('Recorded time: 00:03'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Morning Canyon Ride',
    );
    await tester.ensureVisible(find.text('Save Trip'));
    await tester.tap(find.text('Save Trip'));
    await tester.pumpAndSettle();

    expect(
      find.text('Trip "Morning Canyon Ride" saved to Ride Diary'),
      findsOneWidget,
    );

    // Перехід у вкладку Diary підтверджує появу нової поїздки
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('Ride Diary'), findsOneWidget);
    expect(find.text('Morning Canyon Ride'), findsOneWidget);
    expect(find.text('September 2026 · 4 rides'), findsOneWidget);
  });

  testWidgets('HomeScreen supports Marker CRUD and 3 visibility modes',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const HomeScreen()));

    // За замовчуванням видно і маркери, і плашки, і кнопку Add Marker
    expect(find.byIcon(Icons.water_drop_rounded), findsNWidgets(2));
    expect(find.text('Water station • 0.8 km'), findsOneWidget);
    expect(find.text('Repair shop • 1.2 km'), findsOneWidget);
    expect(find.text('Add Marker'), findsOneWidget);

    // Додавання маркера через + Add Marker -> тап по карті
    await tester.tap(find.text('Add Marker'));
    await tester.pump();
    expect(find.text('Tap map to place marker'), findsOneWidget);

    await tester.tapAt(const Offset(400, 180));
    await tester.pumpAndSettle();
    expect(find.text('New Map Marker'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Scenic Cafe');
    await tester.tap(find.text('MARKER TYPE'));
    await tester.pumpAndSettle();
    expect(find.text('Select Marker Type'), findsOneWidget);
    expect(find.text('Another'), findsOneWidget);
    await tester.tap(find.text('Rest Stop'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Marker'));
    await tester.tap(find.text('Save Marker'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.local_cafe_rounded), findsNWidgets(2));
    expect(find.textContaining('Scenic Cafe •'), findsOneWidget);

    // Редагування маркера через натискання на сам маркер на мапі
    await tester.tap(find.byIcon(Icons.local_cafe_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Marker'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Summit Cafe');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Summit Cafe •'), findsOneWidget);

    // Видалення маркера при натисканні на маркер
    await tester.tap(find.byIcon(Icons.local_cafe_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Delete Marker?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.local_cafe_rounded), findsNothing);

    // Перевірка 3 режимів видимості через кнопку шарів (layers)
    await tester.tap(find.byIcon(Icons.layers_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Marker Visibility'), findsOneWidget);
    expect(find.text('All Markers'), findsOneWidget);
    expect(find.text('Public Markers'), findsOneWidget);
    expect(find.text('Private Markers'), findsOneWidget);

    // Режим 2: лишити тільки маркери
    await tester.tap(find.text('Markers Only'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.water_drop_rounded), findsOneWidget);
    expect(find.text('Water station • 0.8 km'), findsNothing);
    expect(find.text('Add Marker'), findsNothing);

    // Режим 3: сховати всі елементи маркерів
    await tester.tap(find.byIcon(Icons.layers_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide All'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.water_drop_rounded), findsNothing);
    expect(find.text('Water station • 0.8 km'), findsNothing);
    expect(find.text('Add Marker'), findsNothing);

    // Повернення у режим Show All
    await tester.tap(find.byIcon(Icons.layers_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show All'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.water_drop_rounded), findsNWidgets(2));
    expect(find.text('Water station • 0.8 km'), findsOneWidget);
    expect(find.text('Add Marker'), findsOneWidget);
  });

  testWidgets('HomeScreen renders interactive FlutterMap, controls, and saves geo coordinates',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const HomeScreen()));

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(TileLayer), findsOneWidget);
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsOneWidget);

    final initialCamera = MapCamera.of(
      tester.element(find.byType(TileLayer)),
    );
    expect(initialCamera.zoom, 14.0);

    // Zoom in and out using map controls
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(
      MapCamera.of(tester.element(find.byType(TileLayer))).zoom,
      15.0,
    );

    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pumpAndSettle();
    expect(
      MapCamera.of(tester.element(find.byType(TileLayer))).zoom,
      14.0,
    );

    // Toggle dark/light map mode
    await tester.tap(find.byIcon(Icons.light_mode_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    await tester.tap(find.byIcon(Icons.dark_mode_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

    // Recenter resets camera to default location & zoom
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.filter_center_focus_rounded));
    await tester.pumpAndSettle();
    final recentered = MapCamera.of(tester.element(find.byType(TileLayer)));
    expect(recentered.zoom, 14.0);
    expect(recentered.center.latitude, closeTo(47.6395, 0.0001));
    expect(recentered.center.longitude, closeTo(-122.3365, 0.0001));

    // Place marker on real map and verify saved lat/lng & coordinates badge
    await tester.tap(find.text('Add Marker'));
    await tester.pump();
    await tester.tapAt(const Offset(400, 180));
    await tester.pumpAndSettle();

    expect(find.text('New Map Marker'), findsOneWidget);
    expect(find.text('DISTANCE FROM YOU'), findsOneWidget);
    expect(find.text('DISTANCE (KM)'), findsNothing);
    // Only Title and Notes fields are editable; distance is auto-calculated
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.byIcon(Icons.my_location_rounded), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Geo Viewpoint');
    await tester.ensureVisible(find.text('Save Marker'));
    await tester.tap(find.text('Save Marker'));
    await tester.pumpAndSettle();

    final created = BikeDiaryStore.instance.markers.last;
    expect(created.title, 'Geo Viewpoint');
    expect(created.hasCoordinates, isTrue);
    expect(created.latitude, isNot(0.0));
    expect(created.longitude, isNot(0.0));
    expect(created.distanceKm, greaterThan(0.0));
  });

  testWidgets('HomeScreen tracks real-time user location and movement updates',
      (WidgetTester tester) async {
    final locationController = StreamController<LocationSample>.broadcast();
    addTearDown(locationController.close);

    final fakeLocationService = _FakeLocationService(
      initialPosition: LocationSample(
        latitude: 49.8397,
        longitude: 24.0297,
        accuracyMeters: 15.0,
        timestamp: DateTime(2026, 12, 12, 12, 0),
      ),
      positionStream: locationController.stream,
    );

    // Seed a real-coordinate marker in Lviv before building HomeScreen
    BikeDiaryStore.instance.addMarker(
      title: 'Lviv Fountain',
      type: MapMarkerType.water,
      latitude: 49.8490,
      longitude: 24.0385,
      xFraction: 0.5,
      yFraction: 0.4,
      distanceKm: 99.9, // Should be ignored in favor of real user distance
    );

    await tester.pumpWidget(
      wrapWithProviders(HomeScreen(locationService: fakeLocationService)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lviv Fountain • 1.2 km'), findsOneWidget);

    // Camera centers on real GPS location and shows accuracy halo
    var camera = MapCamera.of(tester.element(find.byType(TileLayer)));
    expect(camera.center.latitude, closeTo(49.8397, 0.0001));
    expect(camera.center.longitude, closeTo(24.0297, 0.0001));
    expect(find.byType(CircleLayer), findsOneWidget);

    // Emit movement -> dot & camera follow the user, and marker distance shrinks
    locationController.add(
      LocationSample(
        latitude: 49.8425,
        longitude: 24.0340,
        accuracyMeters: 12.0,
        timestamp: DateTime(2026, 12, 12, 12, 1),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lviv Fountain • 0.8 km'), findsOneWidget);

    camera = MapCamera.of(tester.element(find.byType(TileLayer)));
    expect(camera.center.latitude, closeTo(49.8425, 0.0001));
    expect(camera.center.longitude, closeTo(24.0340, 0.0001));

    var userMarker = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers
        .firstWhere((m) => m.key == const ValueKey('user-location-marker'));
    expect(userMarker.point.latitude, closeTo(49.8425, 0.0001));
    expect(userMarker.point.longitude, closeTo(24.0340, 0.0001));

    // Manual drag pauses camera follow, while the user dot still moves
    await tester.dragFrom(const Offset(400, 220), const Offset(120, 60));
    await tester.pumpAndSettle();

    locationController.add(
      LocationSample(
        latitude: 49.8460,
        longitude: 24.0385,
        accuracyMeters: 10.0,
        timestamp: DateTime(2026, 12, 12, 12, 2),
      ),
    );
    await tester.pumpAndSettle();

    userMarker = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers
        .firstWhere((m) => m.key == const ValueKey('user-location-marker'));
    expect(userMarker.point.latitude, closeTo(49.8460, 0.0001));
    expect(userMarker.point.longitude, closeTo(24.0385, 0.0001));
    expect(find.text('Lviv Fountain • 0.3 km'), findsOneWidget);

    // Tapping chip opens read-only auto-calculated distance inside MarkerFormSheet
    await tester.ensureVisible(find.text('Lviv Fountain • 0.3 km'));
    await tester.tap(find.text('Lviv Fountain • 0.3 km'));
    await tester.pumpAndSettle();
    expect(find.text('DISTANCE FROM YOU'), findsOneWidget);
    expect(find.text('0.3 km'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // Tapping focus button recenters back on the moved user dot
    await tester.tap(find.byIcon(Icons.filter_center_focus_rounded));
    await tester.pumpAndSettle();
    camera = MapCamera.of(tester.element(find.byType(TileLayer)));
    expect(camera.center.latitude, closeTo(49.8460, 0.0001));
    expect(camera.center.longitude, closeTo(24.0385, 0.0001));

    // Start tracking and move ~0.9 km -> draws PolylineLayer and saves real distance & routePoints
    await tester.tap(find.text('Start Tracking'));
    await tester.pump();
    locationController.add(
      LocationSample(
        latitude: 49.8540,
        longitude: 24.0410,
        accuracyMeters: 10.0,
        timestamp: DateTime(2026, 12, 12, 12, 3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PolylineLayer), findsOneWidget);

    await tester.tap(find.text('Stop Tracking'));
    await tester.pumpAndSettle();
    expect(find.text('Save Recorded Trip'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'GPS Lviv Ride');
    await tester.ensureVisible(find.text('Save Trip'));
    await tester.tap(find.text('Save Trip'));
    await tester.pumpAndSettle();

    final savedTrip = BikeDiaryStore.instance.trips.first;
    expect(savedTrip.title, 'GPS Lviv Ride');
    expect(savedTrip.distanceKm, greaterThanOrEqualTo(0.8));
    expect(savedTrip.routePoints.length, 2);
  });

  testWidgets('SettingsScreen, EditProfileScreen and LocalStorageService update profile & preferences via ProfileProvider',
      (WidgetTester tester) async {
    final fakeRepo = _FakeAuthRepository();
    final authProvider = AuthProvider(authRepository: fakeRepo);
    final profileProvider = ProfileProvider(authRepository: fakeRepo);
    await tester.pumpWidget(
      wrapWithProviders(
        const SettingsScreen(),
        authProvider: authProvider,
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.text('Metric • km, kg'), findsOneWidget);
    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.text('Change Password'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);

    // Зміна одиниць вимірювання (useMiles -> Imperial) та збереження в SharedPreferences
    await tester.ensureVisible(find.text('Measurement units'));
    await tester.tap(find.text('Measurement units'));
    await tester.pumpAndSettle();
    expect(find.text('Select Measurement Units'), findsOneWidget);
    await tester.tap(find.text('Imperial • mi, lbs'));
    await tester.pumpAndSettle();
    expect(find.text('Imperial • mi, lbs'), findsOneWidget);
    expect(await LocalStorageService.instance.loadUseMiles(), isTrue);

    // Перемикач нагадувань про обслуговування
    await tester.ensureVisible(find.text('Maintenance reminders'));
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(
      await LocalStorageService.instance.loadMaintenanceAlerts(),
      isFalse,
    );

    // Перехід у EditProfileScreen і реактивне оновлення профілю
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Save Changes'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Olena Updated');
    await tester.enterText(
      find.byType(TextField).at(1),
      'olena.updated@example.com',
    );
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Olena Updated'), findsOneWidget);
    expect(find.text('olena.updated@example.com'), findsOneWidget);
  });

  testWidgets('EditProfileScreen renders fields and Save button',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const EditProfileScreen()));
    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
  });

  testWidgets('ChangePasswordScreen renders password fields and Update button',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrapWithProviders(const ChangePasswordScreen()));
    expect(find.text('Change Password'), findsOneWidget);
    expect(find.text('Update Password'), findsOneWidget);
  });

  test('ProfileProvider converts distance, speed, weight, elevation, and km-based components accurately',
      () async {
    final profile = ProfileProvider(authRepository: _FakeAuthRepository());
    expect(profile.useMiles, isFalse);
    expect(profile.distanceUnit, 'km');
    expect(profile.speedUnit, 'km/h');
    expect(profile.weightUnit, 'kg');
    expect(profile.elevationUnit, 'm');
    expect(profile.convertDistance(100), 100);
    expect(profile.formatComponentUnit('hours'), 'hours');

    await profile.setUseMiles(true);
    expect(profile.distanceUnit, 'mi');
    expect(profile.speedUnit, 'mph');
    expect(profile.weightUnit, 'lbs');
    expect(profile.elevationUnit, 'ft');
    expect(profile.convertDistance(100), closeTo(62.1371, 0.001));
    expect(profile.toMetricDistance(profile.convertDistance(42.5)), closeTo(42.5, 0.001));
    expect(profile.convertSpeed(30), closeTo(18.64113, 0.001));
    expect(profile.toMetricSpeed(profile.convertSpeed(30)), closeTo(30, 0.001));
    expect(profile.convertWeight(10), closeTo(22.0462, 0.001));
    expect(profile.toMetricWeight(profile.convertWeight(13.8)), closeTo(13.8, 0.001));
    expect(profile.convertElevation(100), closeTo(328.084, 0.001));
    expect(profile.toMetricElevation(profile.convertElevation(290)), closeTo(290, 0.01));
    expect(profile.formatComponentUnit('km'), 'mi');
    expect(profile.formatComponentUnit('hours'), 'hours');
    expect(profile.convertComponentValue(50, 'hours'), 50);
    expect(profile.toMetricComponentValue(50, 'hours'), 50);
    expect(profile.convertComponentValue(1000, 'km'), closeTo(621.371, 0.01));
  });

  testWidgets('Imperial mode converts units across Map, Garage, Bike Health, Diary, and forms',
      (WidgetTester tester) async {
    final profileProvider =
        ProfileProvider(authRepository: _FakeAuthRepository());
    await profileProvider.setUseMiles(true);

    // 1. SettingsScreen displays Measurement units cleanly on narrow screens
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrapWithProviders(
        const SettingsScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Measurement units'), findsOneWidget);
    expect(find.text('Imperial • mi, lbs'), findsOneWidget);

    // Reset to larger test viewport for scrolling complex screens cleanly
    tester.view.physicalSize = const Size(800, 1200);

    // 2. HomeScreen shows marker distances & active bike picker in miles
    await tester.pumpWidget(
      wrapWithProviders(
        const HomeScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Water station • 0.5 mi'), findsOneWidget);
    expect(find.text('Repair shop • 0.7 mi'), findsOneWidget);
    expect(find.textContaining('km'), findsNothing);

    await tester.tap(find.text('Water station • 0.5 mi'));
    await tester.pumpAndSettle();
    expect(find.text('0.5 mi'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // 3. GarageScreen & BikeHealthScreen show miles on all components
    await tester.pumpWidget(
      wrapWithProviders(
        const GarageScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.textContaining('mi'), findsWidgets);
    expect(find.textContaining('km'), findsNothing);

    final activeBike = BikeDiaryStore.instance.bikes.first;
    await tester.pumpWidget(
      wrapWithProviders(
        BikeHealthScreen(bikeId: activeBike.id),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('87 / 932 mi'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('559 / 621 mi'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('559 / 621 mi'), findsOneWidget);

    // 4. EditBikeScreen shows WEIGHT IN LBS + mi, and converts edits back to metric
    await tester.pumpWidget(
      wrapWithProviders(
        EditBikeScreen(bikeId: activeBike.id),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('WEIGHT IN LBS'), findsOneWidget);
    expect(find.textContaining('lbs'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '22.0');
    await tester.enterText(find.byType(TextField).at(2), '1000 mi');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final updatedBike = BikeDiaryStore.instance.getBikeById(activeBike.id)!;
    expect(updatedBike.weightKg, closeTo(22.0 / 2.20462, 0.05));
    expect(updatedBike.mileageKm, closeTo(1000 / 0.621371, 0.5));

    // 5. RideDiaryScreen & TripDetailsScreen display mi, mph, ft and edit in Imperial
    await tester.pumpWidget(
      wrapWithProviders(
        const RideDiaryScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('59.3 mi · 4h 26m'), findsOneWidget);
    expect(find.text('20.3 mi'), findsOneWidget);
    expect(find.textContaining('km'), findsNothing);

    final firstTrip = BikeDiaryStore.instance.trips.first;
    await tester.pumpWidget(
      wrapWithProviders(
        TripDetailsScreen(tripId: firstTrip.id),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('20.3 mi'), findsOneWidget);
    expect(find.text('13.9 mph'), findsOneWidget);
    expect(find.text('26.0 mph'), findsOneWidget);
    expect(find.text('1260 ft'), findsOneWidget);

    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    expect(find.text('DISTANCE (MI)'), findsOneWidget);
    expect(find.text('AVG SPEED (MPH)'), findsOneWidget);
    expect(find.text('ELEVATION (FT)'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), '10.0');
    await tester.enterText(find.byType(TextFormField).at(5), '1000');
    await tester.ensureVisible(find.text('Save Trip Changes'));
    await tester.tap(find.text('Save Trip Changes'));
    await tester.pumpAndSettle();

    final updatedTrip = BikeDiaryStore.instance.trips.first;
    expect(updatedTrip.distanceKm, closeTo(10.0 / 0.621371, 0.05));
    expect(updatedTrip.elevationGainM, closeTo(1000 / 3.28084, 2));
  });

  testWidgets('GPS precision options persist and reconfigure HomeScreen LocationService',
      (WidgetTester tester) async {
    final profileProvider =
        ProfileProvider(authRepository: _FakeAuthRepository());
    final controller = StreamController<LocationSample>.broadcast();
    addTearDown(controller.close);
    final fakeLocationService = _FakeLocationService(
      initialPosition: LocationSample(
        latitude: 49.8397,
        longitude: 24.0297,
        timestamp: DateTime(2026, 12, 12, 12, 0),
      ),
      positionStream: controller.stream,
    );

    // 1. SettingsScreen allows selecting High accuracy / Balanced / Battery saver
    await tester.pumpWidget(
      wrapWithProviders(
        const SettingsScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('GPS precision'), findsOneWidget);
    expect(find.text('High accuracy'), findsOneWidget);

    await tester.ensureVisible(find.text('GPS precision'));
    await tester.tap(find.text('GPS precision'));
    await tester.pumpAndSettle();
    expect(find.text('Select GPS Precision'), findsOneWidget);
    expect(find.text('Balanced'), findsOneWidget);
    expect(find.text('Battery saver'), findsOneWidget);

    await tester.tap(find.text('Balanced'));
    await tester.pumpAndSettle();
    expect(profileProvider.gpsPrecision, GpsPrecision.balanced);
    expect(
      await LocalStorageService.instance.loadGpsPrecision(),
      GpsPrecision.balanced,
    );
    expect(find.text('Balanced'), findsOneWidget);

    // 2. HomeScreen reads active GPS precision and updates stream on change
    await tester.pumpWidget(
      wrapWithProviders(
        HomeScreen(locationService: fakeLocationService),
        profileProvider: profileProvider,
      ),
    );
    await tester.pump();
    expect(fakeLocationService.lastCurrentPrecision, GpsPrecision.balanced);
    expect(fakeLocationService.lastWatchPrecision, GpsPrecision.balanced);
    expect(fakeLocationService.lastWatchDistanceFilterMeters, 10);

    await profileProvider.setGpsPrecision(GpsPrecision.batterySaver);
    await tester.pump();
    expect(fakeLocationService.lastWatchPrecision, GpsPrecision.batterySaver);
    expect(fakeLocationService.lastWatchDistanceFilterMeters, 30);
  });

  testWidgets('Ukrainian localization switches UI across Settings, Home, Garage, Diary, and Auth',
      (WidgetTester tester) async {
    final profileProvider =
        ProfileProvider(authRepository: _FakeAuthRepository());

    // Verify Measurement units tile fits cleanly on narrow (320px) screens
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrapWithProviders(
        const SettingsScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Measurement units'), findsOneWidget);

    // Switch language to Українська via SettingsScreen
    tester.view.physicalSize = const Size(800, 1200);
    await tester.ensureVisible(find.text('App language'));
    await tester.tap(find.text('App language'));
    await tester.pumpAndSettle();
    expect(find.text('Select Language'), findsOneWidget);
    await tester.tap(find.text('Українська'));
    await tester.pumpAndSettle();

    expect(profileProvider.localeCode, 'uk');
    expect(await LocalStorageService.instance.loadLocaleCode(), 'uk');
    expect(find.text('Налаштування'), findsWidgets);
    expect(find.text('Одиниці виміру'), findsOneWidget);
    expect(find.text('Метрична • км, кг'), findsOneWidget);
    expect(find.text('Точність GPS'), findsOneWidget);
    expect(find.text('Висока точність'), findsOneWidget);
    expect(find.text('Мова додатка'), findsOneWidget);
    expect(find.text('Вийти'), findsOneWidget);

    // Verify GPS Precision sheet labels in Ukrainian
    await tester.ensureVisible(find.text('Точність GPS'));
    await tester.tap(find.text('Точність GPS'));
    await tester.pumpAndSettle();
    expect(find.text('Оберіть точність GPS'), findsOneWidget);
    expect(find.text('Збалансований'), findsOneWidget);
    expect(find.text('Економія заряду'), findsOneWidget);
    await tester.tap(find.text('Збалансований'));
    await tester.pumpAndSettle();

    // Verify HomeScreen & BottomNav in Ukrainian
    await tester.pumpWidget(
      wrapWithProviders(
        const HomeScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Готовий до поїздки'), findsOneWidget);
    expect(find.text('Додати маркер'), findsOneWidget);
    expect(find.text('Почати трекінг'), findsOneWidget);
    expect(find.text('Гараж'), findsOneWidget);
    expect(find.text('Мапа'), findsOneWidget);
    expect(find.text('Щоденник'), findsOneWidget);
    expect(find.text('Налаштування'), findsOneWidget);

    // Verify Garage & BikeHealth in Ukrainian (with км / год)
    await tester.pumpWidget(
      wrapWithProviders(
        const GarageScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Мої велосипеди'), findsOneWidget);
    expect(find.textContaining('км'), findsWidgets);

    final bike = BikeDiaryStore.instance.bikes.first;
    await tester.pumpWidget(
      wrapWithProviders(
        BikeHealthScreen(bikeId: bike.id),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Стан і характеристики'), findsOneWidget);
    expect(find.text('140 / 1,500 км'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('900 / 1,000 км'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('900 / 1,000 км'), findsOneWidget);

    // Verify RideDiaryScreen & LoginScreen in Ukrainian
    await tester.pumpWidget(
      wrapWithProviders(
        const RideDiaryScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Щоденник поїздок'), findsOneWidget);
    expect(find.text('УСЬОГО ЗА ВЕРЕСЕНЬ'), findsOneWidget);
    expect(find.text('95.5 км · 4h 26m'), findsOneWidget);

    await tester.pumpWidget(
      wrapWithProviders(
        const LoginScreen(),
        profileProvider: profileProvider,
      ),
    );
    expect(find.text('Увійти'), findsOneWidget);
    await tester.tap(find.text('Увійти'));
    await tester.pump();
    expect(find.text('Введіть електронну пошту'), findsOneWidget);
  });

  testWidgets(
      'Add forms start with empty fields and all component limits use distance',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    BikeDiaryStore.instance.resetToInitialData();

    // Verify all seeded components on every bike use distance units (no 'hours')
    final seededComponents =
        BikeDiaryStore.instance.bikes.expand((b) => b.components).toList();
    expect(seededComponents, isNotEmpty);
    expect(seededComponents.every((c) => c.unit == 'km'), isTrue);
    final seededFork =
        seededComponents.firstWhere((c) => c.name == 'Suspension Fork');
    expect(seededFork.currentUsage, 900);
    expect(seededFork.limit, 1000);

    // Verify AddBikeScreen starts with all TextFields empty
    await tester.pumpWidget(wrapWithProviders(const AddBikeScreen()));
    for (final widget in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(widget.controller?.text ?? '', isEmpty);
    }

    // Save a bike leaving optional mileage/weight/limit fields empty
    await tester.enterText(find.byType(TextField).at(0), 'Canyon');
    await tester.enterText(find.byType(TextField).at(1), 'Grizl');
    await tester.ensureVisible(find.text('Save Bicycle & Components'));
    await tester.tap(find.text('Save Bicycle & Components'));
    await tester.pumpAndSettle();

    final createdBike = BikeDiaryStore.instance.bikes
        .firstWhere((b) => b.fullName == 'Canyon Grizl');
    expect(createdBike.mileageKm, 0);
    expect(createdBike.components, isNotEmpty);
    expect(createdBike.components.every((c) => c.unit == 'km'), isTrue);

    // Verify TrackedComponentsSheet starts with all TextFields empty
    await tester.pumpWidget(
      wrapWithProviders(const Scaffold(body: TrackedComponentsSheet())),
    );
    for (final widget in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(widget.controller?.text ?? '', isEmpty);
    }

    // Verify NewMaintenanceEntryScreen starts with all TextFields empty
    await tester.pumpWidget(
      wrapWithProviders(const NewMaintenanceEntryScreen()),
    );
    for (final widget in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(widget.controller?.text ?? '', isEmpty);
    }
  });

  testWidgets(
      'ServiceLogScreen renders new entries on narrow screens without card overflow',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    BikeDiaryStore.instance.resetToInitialData();
    final profileProvider =
        ProfileProvider(authRepository: _FakeAuthRepository());

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrapWithProviders(
        const ServiceLogScreen(),
        profileProvider: profileProvider,
      ),
    );

    // Add a new maintenance entry (creates a full-year dateLabel like "Dec 13, 2026")
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '100.00');
    await tester.pump();
    await tester.tap(find.text('Save & Reset Wear'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Recent service (4)'), findsOneWidget);
    expect(find.text('Reset to 100%'), findsAtLeastNWidgets(1));

    // Verify ultra-narrow width + Ukrainian badge wraps safely with zero overflow
    tester.view.physicalSize = const Size(320, 740);
    await profileProvider.setLocaleCode('uk');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Скинуто до 100%'), findsAtLeastNWidgets(1));
  });

  testWidgets('AppConfig switches dev and prod environments across UI',
      (WidgetTester tester) async {
    addTearDown(AppConfig.resetForTest);

    expect(AppConfig.fromName('dev').isDev, isTrue);
    expect(AppConfig.fromName('prod').isProd, isTrue);

    AppConfig.configure(AppConfig.dev);
    await tester.pumpWidget(const BikeDiaryApp(config: AppConfig.dev));
    expect(find.byType(Banner), findsOneWidget);
    expect(find.text('DEV · v1.0.0-dev'), findsOneWidget);

    await tester.pumpWidget(wrapWithProviders(const SettingsScreen()));
    await tester.ensureVisible(
      find.text('Bike Diary Dev · v1.0.0-dev · Development (dev)'),
    );
    expect(
      find.text('Bike Diary Dev · v1.0.0-dev · Development (dev)'),
      findsOneWidget,
    );

    AppConfig.configure(AppConfig.prod);
    await tester.pumpWidget(const BikeDiaryApp(config: AppConfig.prod));
    expect(find.byType(Banner), findsNothing);
    expect(find.text('DEV · v1.0.0-dev'), findsNothing);

    await tester.pumpWidget(wrapWithProviders(const SettingsScreen()));
    await tester.ensureVisible(
      find.text('Bike Diary · v1.0.0 · Production (prod)'),
    );
    expect(
      find.text('Bike Diary · v1.0.0 · Production (prod)'),
      findsOneWidget,
    );
  });

  testWidgets(
      'HomeScreen enables foreground background service and records curved route while paused',
      (WidgetTester tester) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    final locationController = StreamController<LocationSample>.broadcast();
    addTearDown(locationController.close);

    final t0 = DateTime(2026, 12, 14, 10, 0, 0);
    final fakeLocationService = _FakeLocationService(
      initialPosition: LocationSample(
        latitude: 49.8397,
        longitude: 24.0297,
        accuracyMeters: 10.0,
        timestamp: t0,
      ),
      positionStream: locationController.stream,
    );

    await tester.pumpWidget(
      wrapWithProviders(HomeScreen(locationService: fakeLocationService)),
    );
    await tester.pumpAndSettle();

    // Foreground idle stream must NOT start Android foreground service / wake lock.
    expect(fakeLocationService.lastBackgroundConfig, isNull);
    expect(fakeLocationService.watchBackgroundHistory.length, 1);

    // Start tracking -> switches watchPosition into background foreground-service mode.
    await tester.tap(find.text('Start Tracking'));
    await tester.pump();
    expect(fakeLocationService.lastBackgroundConfig, isNotNull);
    expect(fakeLocationService.lastBackgroundConfig!.enableWakeLock, isTrue);
    expect(
      fakeLocationService.lastBackgroundConfig!.notificationTitle,
      'Bike Diary — Recording Ride',
    );
    expect(fakeLocationService.watchBackgroundHistory.length, 2);

    // Simulate minimizing the app during tracking and receiving curved GPS updates.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    locationController.add(
      LocationSample(
        latitude: 49.8442,
        longitude: 24.0297,
        accuracyMeters: 8.0,
        timestamp: t0.add(const Duration(minutes: 2)),
      ),
    );
    locationController.add(
      LocationSample(
        latitude: 49.8442,
        longitude: 24.0390,
        accuracyMeters: 8.0,
        timestamp: t0.add(const Duration(minutes: 4)),
      ),
    );
    await tester.idle();

    // Resume app -> requests fresh current position and renders full curved polyline.
    fakeLocationService.currentPositionOverride = LocationSample(
      latitude: 49.8480,
      longitude: 24.0390,
      accuracyMeters: 8.0,
      timestamp: t0.add(const Duration(minutes: 5)),
    );
    final callsBeforeResume = fakeLocationService.getCurrentPositionCallCount;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(
      fakeLocationService.getCurrentPositionCallCount,
      greaterThan(callsBeforeResume),
    );

    final polylineLayer =
        tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(polylineLayer.polylines.first.points.length, 4);

    // Stop tracking -> restores foreground-only watch stream and keeps all route points.
    await tester.tap(find.text('Stop Tracking'));
    await tester.pumpAndSettle();
    expect(fakeLocationService.lastBackgroundConfig, isNull);
    expect(fakeLocationService.watchBackgroundHistory.length, 3);

    expect(find.text('Save Recorded Trip'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Background Lviv');
    await tester.ensureVisible(find.text('Save Trip'));
    await tester.tap(find.text('Save Trip'));
    await tester.pumpAndSettle();

    final savedTrip = BikeDiaryStore.instance.trips.first;
    expect(savedTrip.title, 'Background Lviv');
    expect(savedTrip.routePoints.length, 4);
    expect(savedTrip.routePoints[1].lat, closeTo(49.8442, 0.0001));
    expect(savedTrip.routePoints[2].lng, closeTo(24.0390, 0.0001));
  });

  testWidgets(
      'HomeScreen live tracking banner shows current speed between elapsed time and distance',
      (WidgetTester tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);

    final locationController = StreamController<LocationSample>.broadcast();
    addTearDown(locationController.close);

    final t0 = DateTime(2026, 12, 14, 14, 0, 0);
    final fakeLocationService = _FakeLocationService(
      initialPosition: LocationSample(
        latitude: 49.8397,
        longitude: 24.0297,
        accuracyMeters: 8.0,
        timestamp: t0,
      ),
      positionStream: locationController.stream,
    );
    final profileProvider = ProfileProvider();

    await tester.pumpWidget(
      wrapWithProviders(
        HomeScreen(locationService: fakeLocationService),
        profileProvider: profileProvider,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Tracking'));
    await tester.pump();

    expect(find.text('ELAPSED TIME'), findsOneWidget);
    expect(find.text('CURRENT SPEED'), findsOneWidget);
    expect(find.text('DISTANCE'), findsOneWidget);
    expect(find.text('0.0 km/h'), findsOneWidget);

    final timeX = tester.getCenter(find.text('ELAPSED TIME')).dx;
    final speedX = tester.getCenter(find.text('CURRENT SPEED')).dx;
    final distanceX = tester.getCenter(find.text('DISTANCE')).dx;
    expect(timeX, lessThan(speedX));
    expect(speedX, lessThan(distanceX));

    // Moving fix with 6.5 m/s -> 23.4 km/h
    locationController.add(
      LocationSample(
        latitude: 49.8415,
        longitude: 24.0297,
        speedMps: 6.5,
        accuracyMeters: 8.0,
        timestamp: t0.add(const Duration(seconds: 20)),
      ),
    );
    await tester.pump();
    expect(find.text('23.4 km/h'), findsOneWidget);

    // Compact phone width (360dp) + Ukrainian localization renders without overflow
    await profileProvider.setLocaleCode('uk');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('ТРИВАЛІСТЬ'), findsOneWidget);
    expect(find.text('ТЕПЕРІШНЯ ШВИДКІСТЬ'), findsOneWidget);
    expect(find.text('ВІДСТАНЬ'), findsOneWidget);
    expect(find.text('23.4 км/год'), findsOneWidget);

    // Imperial converts speed to mph
    await profileProvider.setUnitSystem(MeasurementUnitSystem.imperial);
    await tester.pumpAndSettle();
    expect(find.text('14.5 mph'), findsOneWidget);
  });

  testWidgets(
      'TripFormSheet renders Ukrainian recorded trip header and labels without overflow on narrow screens',
      (WidgetTester tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 740);

    final profileProvider = ProfileProvider();
    await profileProvider.setLocaleCode('uk');
    await profileProvider.setUnitSystem(MeasurementUnitSystem.metricMeters);

    await tester.pumpWidget(
      wrapWithProviders(
        const Scaffold(
          body: TripFormSheet(
            initialBikeName: 'bike 1',
            initialLocation: '49.8391, 24.0195',
            initialDurationMinutes: 0,
            initialDistanceKm: 0.0,
            initialAvgSpeedKmh: 0.0,
            initialMaxSpeedKmh: 0.0,
            initialElevationGainM: 0,
            recordedDurationLabel: '00:00',
          ),
        ),
        profileProvider: profileProvider,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Зберегти записану поїздку'), findsOneWidget);
    expect(find.text('Записаний час: 00:00'), findsOneWidget);
    expect(find.text('СЕР. ШВИДКІСТЬ (КМ/ГОД)'), findsOneWidget);
  });

  testWidgets(
      'TripDetailsScreen top-left On Map button opens route on HomeScreen and fits camera',
      (WidgetTester tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(480, 800);

    final routeTrip = TripModel(
      id: 'trip-route-show-1',
      bikeId: 'bike-trek-marlin-7',
      title: 'Rudno Trail Loop',
      location: 'Rudno',
      date: DateTime(2026, 12, 14, 17, 0),
      dateTimeLabel: 'Just now',
      bikeName: 'Trek Marlin 7',
      distanceKm: 39.88,
      durationMinutes: 58,
      avgSpeedKmh: 41.5,
      maxSpeedKmh: 98.2,
      elevationGainM: 293,
      notes: 'Evening ride route',
      accentColor: const Color(0xFF5CF362),
      routePoints: [
        RoutePoint(
          lat: 49.8500,
          lng: 23.7200,
          timestamp: DateTime(2026, 12, 14, 17, 0),
        ),
        RoutePoint(
          lat: 49.8300,
          lng: 23.8600,
          timestamp: DateTime(2026, 12, 14, 17, 30),
        ),
        RoutePoint(
          lat: 49.8100,
          lng: 24.0000,
          timestamp: DateTime(2026, 12, 14, 17, 58),
        ),
      ],
    );
    BikeDiaryStore.instance.insertTrip(routeTrip);

    final profileProvider = ProfileProvider();
    final diaryProvider = BikeDiaryProvider();
    await tester.pumpWidget(
      wrapWithProviders(
        const HomeScreen(),
        profileProvider: profileProvider,
        bikeDiaryProvider: diaryProvider,
      ),
    );
    await tester.pumpAndSettle();

    // Navigate from Map -> Diary -> TripDetailsScreen
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rudno Trail Loop'));
    await tester.pumpAndSettle();

    expect(find.text('Trip Details'), findsOneWidget);
    expect(find.text('On Map'), findsOneWidget);
    expect(find.text('Edit'), findsNWidgets(2));

    // Top-left On Map button sits cleanly to the left of the hero Edit pill
    final onMapTopLeft = tester.getTopLeft(find.text('On Map'));
    final heroEditTopLeft = tester.getTopLeft(find.text('Edit').first);
    expect(onMapTopLeft.dx, lessThan(heroEditTopLeft.dx));
    expect((onMapTopLeft.dy - heroEditTopLeft.dy).abs(), lessThan(8));

    // Tap top-left button -> returns to HomeScreen and renders route polyline & endpoints
    await tester.tap(find.text('On Map'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(PolylineLayer), findsOneWidget);
    final polylineLayer =
        tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(polylineLayer.polylines.first.points.length, 3);
    expect(find.byKey(const ValueKey('preview-route-start')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-route-end')), findsOneWidget);
    expect(find.textContaining('Rudno Trail Loop'), findsOneWidget);

    final camera = MapCamera.of(tester.element(find.byType(TileLayer)));
    expect(camera.center.latitude, closeTo(49.83, 0.05));
    expect(camera.center.longitude, closeTo(23.86, 0.1));

    // Closing preview chip clears the route overlay cleanly
    await tester.tap(find.byKey(const ValueKey('clear-route-preview-button')));
    await tester.pumpAndSettle();
    expect(find.byType(PolylineLayer), findsNothing);
    expect(find.byKey(const ValueKey('preview-route-start')), findsNothing);

    // Narrow 320dp Ukrainian check on TripDetailsScreen & HomeScreen preview chip
    tester.view.physicalSize = const Size(320, 740);
    await profileProvider.setLocaleCode('uk');
    final emptyTrip = routeTrip.copyWith(
      id: 'trip-no-gps',
      title: 'Manual Entry',
      routePoints: const [],
    );
    await tester.pumpWidget(
      wrapWithProviders(
        const TripDetailsScreen(tripId: 'trip-route-show-1'),
        profileProvider: profileProvider,
        bikeDiaryProvider: diaryProvider,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('На карті'), findsOneWidget);

    // Tapping empty-route TripDetailsScreen shows localized feedback
    BikeDiaryStore.instance.insertTrip(emptyTrip);
    await tester.pumpWidget(
      wrapWithProviders(
        const TripDetailsScreen(tripId: 'trip-no-gps'),
        profileProvider: profileProvider,
        bikeDiaryProvider: diaryProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('На карті'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ця поїздка не має збереженого GPS-маршруту.'),
      findsOneWidget,
    );

    // Narrow 360dp Ukrainian check for HomeScreen route preview chip & overlay
    tester.view.physicalSize = const Size(360, 800);
    diaryProvider.showTripOnMap(routeTrip);
    await tester.pumpWidget(
      wrapWithProviders(
        const HomeScreen(),
        profileProvider: profileProvider,
        bikeDiaryProvider: diaryProvider,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(PolylineLayer), findsOneWidget);
    expect(find.textContaining('Rudno Trail Loop'), findsOneWidget);
  });

  testWidgets(
      'Added trips show exact date and time instead of Just now on RideDiaryScreen and TripDetailsScreen',
      (WidgetTester tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(480, 800);

    final diaryProvider = BikeDiaryProvider();
    final profileProvider = ProfileProvider();

    final createdTrip = await diaryProvider.addTrip(
      title: 'Evening Stamp Ride',
      location: 'Stryiskyi Park',
      bikeName: 'Trek Marlin 7',
      distanceKm: 14.5,
      durationMinutes: 42,
      avgSpeedKmh: 20.7,
      maxSpeedKmh: 33.1,
      elevationGainM: 120,
      notes: 'Timestamp check',
    );
    expect(createdTrip, isNotNull);
    expect(createdTrip!.createdAt, isNotNull);
    expect(createdTrip.dateTimeLabel.toLowerCase(), isNot(contains('just now')));

    final expectedNewEn =
        TripModel.formatAddedDateTime(createdTrip.createdAt!, isUk: false);
    final expectedNewUk =
        TripModel.formatAddedDateTime(createdTrip.createdAt!, isUk: true);

    // Also verify legacy saved trips with dateTimeLabel == "Just now" show endedAt timestamp
    final legacyAddedAt = DateTime(2026, 12, 13, 15, 42);
    BikeDiaryStore.instance.insertTrip(
      TripModel(
        id: 'trip-legacy-just-now',
        title: 'Legacy Cached Ride',
        location: 'Tarasa Shevchenka St',
        date: legacyAddedAt.subtract(const Duration(minutes: 58)),
        startedAt: legacyAddedAt.subtract(const Duration(minutes: 58)),
        endedAt: legacyAddedAt,
        dateTimeLabel: 'Just now',
        bikeName: 'bike 1',
        distanceKm: 39.88,
        durationMinutes: 58,
        avgSpeedKmh: 41.5,
        maxSpeedKmh: 98.2,
        elevationGainM: 293,
        notes: 'Legacy trip',
        accentColor: const Color(0xFF5CF362),
      ),
    );

    await tester.pumpWidget(
      wrapWithProviders(
        const RideDiaryScreen(),
        profileProvider: profileProvider,
        bikeDiaryProvider: diaryProvider,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Just now'), findsNothing);
    expect(find.text(expectedNewEn), findsOneWidget);
    expect(find.text('Dec 13, 2026 · 3:42 PM'), findsOneWidget);

    // Open TripDetailsScreen for legacy trip -> shows added date & time, not Just now
    await tester.tap(find.text('Legacy Cached Ride'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Just now'), findsNothing);
    expect(find.text('Dec 13, 2026 · 3:42 PM · bike 1'), findsOneWidget);

    // Switch to Ukrainian -> formats localized dd.MM.yyyy · HH:mm without overflow at 360dp
    tester.view.physicalSize = const Size(360, 800);
    await profileProvider.setLocaleCode('uk');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('13.12.2026 · 15:42 · bike 1'), findsOneWidget);

    // Return to RideDiaryScreen and verify Ukrainian format on list cards
    tester.view.physicalSize = const Size(480, 800);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(RideDiaryScreen), findsOneWidget);
    expect(find.text(expectedNewUk), findsOneWidget);
    expect(find.text('13.12.2026 · 15:42'), findsOneWidget);
  });

  testWidgets(
      'Bike selectors show corresponding bike photo in ACTIVE BIKE card, Select Active Bike sheet, and TripFormSheet',
      (WidgetTester tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);

    final tempDir = Directory.systemTemp.createTempSync('bike_selector_photos_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    final bike1Photo = File('${tempDir.path}/trek.png')..writeAsBytesSync(pngBytes);
    final bike2Photo = File('${tempDir.path}/topstone.png')..writeAsBytesSync(pngBytes);

    final store = BikeDiaryStore.instance;
    final firstBike = store.bikes[0];
    final secondBike = store.bikes[1];
    store.insertBike(firstBike.copyWith(imageUrl: bike1Photo.path));
    store.insertBike(secondBike.copyWith(imageUrl: bike2Photo.path));
    final garageProvider = GarageProvider();

    await tester.pumpWidget(
      wrapWithProviders(
        const HomeScreen(),
        garageProvider: garageProvider,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 1. ACTIVE BIKE card renders bike 1's photo
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike1Photo.path,
      ),
      findsOneWidget,
    );

    // 2. Open Select Active Bike sheet -> shows both bikes' photos and Without bike icon
    await tester.tap(find.text('ACTIVE BIKE'));
    await tester.pumpAndSettle();
    expect(find.text('Select Active Bike'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike1Photo.path,
      ),
      findsNWidgets(2), // card behind sheet + option in sheet
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike2Photo.path,
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.do_not_disturb_on_outlined), findsOneWidget);

    // 3. Selecting bike 2 updates ACTIVE BIKE card photo to bike 2's photo
    await tester.tap(find.text('Cannondale Topstone'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike2Photo.path,
      ),
      findsOneWidget,
    );

    // 4. TripFormSheet BICYCLE selector & Select Bicycle sheet also render bike photos
    await tester.pumpWidget(
      wrapWithProviders(
        const Scaffold(body: TripFormSheet()),
        garageProvider: garageProvider,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike2Photo.path,
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('BICYCLE'));
    await tester.pumpAndSettle();
    expect(find.text('Select Bicycle'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike1Photo.path,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is BikeImageDisplay && w.imageUrl == bike2Photo.path,
      ),
      findsNWidgets(2),
    );
  });
}
