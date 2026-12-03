import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Системні пакети Firebase
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:provider/provider.dart';

// Внутрішні модулі та провайдери
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/bike_diary_provider.dart';
import 'providers/garage_provider.dart';
import 'providers/profile_provider.dart';
import 'services/local_storage_service.dart';

// Екрани авторизації та налаштувань
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/diary/ride_diary_screen.dart';
import 'screens/diary/trip_details_screen.dart';
import 'screens/garage/add_bike_screen.dart';
import 'screens/garage/bike_health_screen.dart';
import 'screens/garage/edit_bike_screen.dart';
import 'screens/garage/garage_screen.dart';
import 'screens/garage/new_maintenance_entry_screen.dart';
import 'screens/garage/service_log_screen.dart';
import 'screens/garage/tracked_components_sheet.dart';
import 'screens/home/home_screen.dart';
import 'screens/settings/change_password_screen.dart';
import 'screens/settings/edit_profile_screen.dart';
import 'screens/settings/settings_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await LocalStorageService.instance.init();

  // Ініціалізація Firebase
  await Firebase.initializeApp();

  FlutterError.onError = (errorDetails) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // Відправка тестової події при запуску додатку
  await FirebaseAnalytics.instance.logEvent(
    name: 'lab_3_test_event',
    parameters: {
      'user_action': 'app_launch',
      'screen': 'login',
    },
  );
  runApp(const BikeDiaryApp());
}

class BikeDiaryApp extends StatelessWidget {
  const BikeDiaryApp({super.key});

  static FirebaseAnalytics get analytics => FirebaseAnalytics.instance;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(),
        ),
        ChangeNotifierProvider<ProfileProvider>(
          create: (_) => ProfileProvider()..loadProfile(),
        ),
        ChangeNotifierProvider<GarageProvider>(
          create: (_) => GarageProvider()..loadGarageData(),
        ),
        ChangeNotifierProvider<BikeDiaryProvider>(
          create: (_) => BikeDiaryProvider(),
        ),
      ],
      child: MaterialApp(
        title: 'Bike Diary',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        navigatorObservers: [
          if (Firebase.apps.isNotEmpty)
            FirebaseAnalyticsObserver(analytics: analytics),
        ],
        initialRoute: '/',
        routes: {
          '/': (context) => const AuthGate(),
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/reset-password': (context) => const ResetPasswordScreen(),
          '/home': (context) => const HomeScreen(),
          '/garage': (context) => const GarageScreen(),
          '/add-bike': (context) => const AddBikeScreen(),
          '/bike-health': (context) => const BikeHealthScreen(),
          '/edit-bike': (context) => const EditBikeScreen(),
          '/service-log': (context) => const ServiceLogScreen(),
          '/new-maintenance': (context) => const NewMaintenanceEntryScreen(),
          '/tracked-components': (context) => const Scaffold(
                body: TrackedComponentsSheet(),
              ),
          '/diary': (context) => const RideDiaryScreen(),
          '/trip-details': (context) => const TripDetailsScreen(),
          '/settings': (context) => const SettingsScreen(),
          '/edit-profile': (context) => const EditProfileScreen(),
          '/change-password': (context) => const ChangePasswordScreen(),
        },
      ),
    );
  }
}

class TestCrashScreen extends StatelessWidget {
  const TestCrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crashlytics Test')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () {
                // Виклик примусової тестової помилки Crashlytics
                FirebaseCrashlytics.instance.crash();
              },
              child: const Text('Generate Crash'),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, '/login');
              },
              child: const Text('Go to Login'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Відновлення сеансу користувача через AuthProvider
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = context.watch<AuthProvider>().isAuthenticated;
    return isAuthenticated ? const HomeScreen() : const LoginScreen();
  }
}
