import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lab_3/main.dart';
import 'package:lab_3/providers/auth_provider.dart';
import 'package:lab_3/providers/bike_diary_provider.dart';
import 'package:lab_3/providers/garage_provider.dart';
import 'package:lab_3/providers/profile_provider.dart';
import 'package:lab_3/repositories/auth_repository.dart';
import 'package:lab_3/repositories/bike_diary_store.dart';
import 'package:lab_3/services/local_storage_service.dart';
import 'package:lab_3/screens/auth/login_screen.dart';
import 'package:lab_3/screens/auth/register_screen.dart';
import 'package:lab_3/screens/diary/ride_diary_screen.dart';
import 'package:lab_3/screens/diary/trip_details_screen.dart';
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

    // Режим 2: лишити тільки маркери
    await tester.tap(find.text('Markers Only'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.water_drop_rounded), findsOneWidget);
    expect(find.text('Water station • 0.8 km'), findsNothing);
    expect(find.text('Add Marker'), findsNothing);

    // Режим 3: сховати всі елементи маркерів
    await tester.tap(find.byIcon(Icons.layers_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide All'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.water_drop_rounded), findsNothing);
    expect(find.text('Water station • 0.8 km'), findsNothing);
    expect(find.text('Add Marker'), findsNothing);

    // Повернення у режим Show All
    await tester.tap(find.byIcon(Icons.layers_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show All'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.water_drop_rounded), findsNWidgets(2));
    expect(find.text('Water station • 0.8 km'), findsOneWidget);
    expect(find.text('Add Marker'), findsOneWidget);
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
}
