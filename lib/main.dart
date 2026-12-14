import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Системні пакети Firebase
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:provider/provider.dart';

// Внутрішні модулі та провайдери
import 'config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/bike_diary_provider.dart';
import 'providers/garage_provider.dart';
import 'providers/media_storage_provider.dart';
import 'providers/profile_provider.dart';
import 'services/local_storage_service.dart';
import 'services/wear_alert_service.dart';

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
import 'screens/garage/notifications_screen.dart';
import 'screens/garage/service_log_screen.dart';
import 'screens/garage/tracked_components_sheet.dart';
import 'screens/home/home_screen.dart';
import 'screens/settings/change_password_screen.dart';
import 'screens/settings/edit_profile_screen.dart';
import 'screens/settings/settings_screen.dart';

Future<void> main() => bootstrapApp();

Future<void> bootstrapApp({AppConfig? config}) async {
  WidgetsFlutterBinding.ensureInitialized();

  final resolvedConfig = AppConfig.configure(config ?? AppConfig.resolve());
  if (resolvedConfig.enableVerboseLogging) {
    debugPrint(
      '[BikeDiary][${resolvedConfig.envCode}] '
      'name=${resolvedConfig.appName} version=${resolvedConfig.versionLabel}',
    );
  }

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

  await FirebaseCrashlytics.instance.setCustomKey(
    'app_environment',
    resolvedConfig.envCode,
  );

  // Відправка тестової події при запуску додатку
  await FirebaseAnalytics.instance.logEvent(
    name: 'lab_3_test_event',
    parameters: {
      'user_action': 'app_launch',
      'screen': 'login',
      'environment': resolvedConfig.envCode,
    },
  );
  runApp(BikeDiaryApp(config: resolvedConfig));
}

class BikeDiaryApp extends StatelessWidget {
  final AppConfig? config;

  const BikeDiaryApp({super.key, this.config});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static FirebaseAnalytics get analytics => FirebaseAnalytics.instance;

  @override
  Widget build(BuildContext context) {
    final effectiveConfig = config ?? AppConfig.current;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(),
        ),
        ChangeNotifierProvider<ProfileProvider>(
          create: (_) => ProfileProvider()..loadProfile(),
        ),
        ChangeNotifierProxyProvider<ProfileProvider, GarageProvider>(
          create: (_) => GarageProvider()..loadGarageData(),
          update: (_, profile, garage) {
            final instance = garage ?? (GarageProvider()..loadGarageData());
            instance.syncNotificationSettings(
              maintenanceAlerts: profile.maintenanceAlerts,
              emailNotifications: profile.emailNotifications,
              recipientEmail: profile.email,
              riderName: profile.displayName,
              localeCode: profile.localeCode,
              unitSystem: profile.unitSystem,
            );
            return instance;
          },
        ),
        ChangeNotifierProvider<BikeDiaryProvider>(
          create: (_) => BikeDiaryProvider()..loadAllData(),
        ),
        ChangeNotifierProvider<MediaStorageProvider>(
          create: (_) => MediaStorageProvider(),
        ),
      ],
      child: _OfflineSyncLifecycleHost(
        child: Consumer<ProfileProvider>(
          builder: (context, profile, _) => MaterialApp(
            navigatorKey: navigatorKey,
            title: effectiveConfig.appName,
            debugShowCheckedModeBanner: false,
            builder: (context, child) {
              final content = child ?? const SizedBox.shrink();
              if (!effectiveConfig.showEnvBanner) {
                return content;
              }
              return Banner(
                message: effectiveConfig.envCode.toUpperCase(),
                location: BannerLocation.topEnd,
                color: const Color(0xFFD97706),
                textStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
                child: content,
              );
            },
            locale: Locale(profile.localeCode),
            supportedLocales: const [
              Locale('en'),
              Locale('uk'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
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
              '/notifications': (context) => const NotificationsScreen(),
              '/service-log': (context) => const ServiceLogScreen(),
              '/new-maintenance': (context) =>
                  const NewMaintenanceEntryScreen(),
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
        ),
      ),
    );
  }
}

class _OfflineSyncLifecycleHost extends StatefulWidget {
  final Widget child;

  const _OfflineSyncLifecycleHost({required this.child});

  @override
  State<_OfflineSyncLifecycleHost> createState() =>
      _OfflineSyncLifecycleHostState();
}

class _OfflineSyncLifecycleHostState extends State<_OfflineSyncLifecycleHost>
    with WidgetsBindingObserver {
  final FlutterLocalPushDispatcher _pushDispatcher = FlutterLocalPushDispatcher();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initLocalNotifications());
  }

  Future<void> _initLocalNotifications() async {
    await _pushDispatcher.initialize(onTap: _handleNotificationTap);
    if (!mounted) return;
    if (context.read<ProfileProvider>().maintenanceAlerts) {
      await _pushDispatcher.requestPermission();
    }
  }

  void _handleNotificationTap(WearNotificationPayload payload) {
    final nav = BikeDiaryApp.navigatorKey.currentState;
    if (nav == null) return;
    if (payload.notificationId != null &&
        payload.notificationId!.isNotEmpty &&
        mounted) {
      unawaited(
        context
            .read<GarageProvider>()
            .markNotificationAsRead(payload.notificationId!),
      );
    }
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => BikeHealthScreen(
          bikeId: payload.bikeId,
          initialComponentId: payload.componentId,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(context.read<BikeDiaryProvider>().syncPendingOfflineData());
      final garageProvider = context.read<GarageProvider>();
      unawaited(
        garageProvider.syncPendingGarageData().then(
          (_) => garageProvider.evaluateWearAlerts(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
