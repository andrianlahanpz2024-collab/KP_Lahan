import 'package:flutter/services.dart';

/// Підтримувані середовища виконання застосунку (Android Flavors / entry points / --dart-define).
enum AppEnvironment { dev, prod }

/// Конфігурація середовища виконання (`dev` або `prod`).
class AppConfig {
  final AppEnvironment environment;
  final String appName;
  final String versionLabel;
  final bool showEnvBanner;
  final bool enableVerboseLogging;

  const AppConfig({
    required this.environment,
    required this.appName,
    required this.versionLabel,
    required this.showEnvBanner,
    required this.enableVerboseLogging,
  });

  static const AppConfig dev = AppConfig(
    environment: AppEnvironment.dev,
    appName: 'Bike Diary Dev',
    versionLabel: '1.0.0-dev',
    showEnvBanner: true,
    enableVerboseLogging: true,
  );

  static const AppConfig prod = AppConfig(
    environment: AppEnvironment.prod,
    appName: 'Bike Diary',
    versionLabel: '1.0.0',
    showEnvBanner: false,
    enableVerboseLogging: false,
  );

  static const String _dartDefineEnv = String.fromEnvironment('APP_ENV');

  static AppConfig? _override;

  bool get isDev => environment == AppEnvironment.dev;
  bool get isProd => environment == AppEnvironment.prod;
  String get envCode => isDev ? 'dev' : 'prod';

  String environmentDisplayName({required bool isUk}) {
    if (isDev) {
      return isUk ? 'Розробка (dev)' : 'Development (dev)';
    }
    return isUk ? 'Продакшн (prod)' : 'Production (prod)';
  }

  /// Повертає конфігурацію за назвою середовища або flavor (`dev` чи `prod`).
  static AppConfig fromName(String? rawName) {
    final normalized = rawName?.trim().toLowerCase() ?? '';
    if (normalized == 'dev' || normalized == 'development') {
      return AppConfig.dev;
    }
    return AppConfig.prod;
  }

  /// Визначає активну конфігурацію без ручного редагування коду:
  /// 1) явний override (через `main_dev.dart` / `main_prod.dart`),
  /// 2) `--dart-define=APP_ENV=...`,
  /// 3) `--flavor dev|prod` (`appFlavor`),
  /// 4) стандартне значення `AppConfig.prod`.
  static AppConfig resolve({AppConfig? explicit}) {
    if (explicit != null) return explicit;
    if (_override != null) return _override!;
    if (_dartDefineEnv.trim().isNotEmpty) {
      return fromName(_dartDefineEnv);
    }
    if (appFlavor != null && appFlavor!.trim().isNotEmpty) {
      return fromName(appFlavor);
    }
    return AppConfig.prod;
  }

  static AppConfig get current => resolve();

  static AppConfig configure(AppConfig config) {
    _override = config;
    return config;
  }

  static void resetForTest() {
    _override = null;
  }
}
