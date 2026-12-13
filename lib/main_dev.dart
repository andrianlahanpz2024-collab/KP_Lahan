import 'config/app_config.dart';
import 'main.dart';

/// Точка входу для dev-конфігурації (`flutter run --flavor dev -t lib/main_dev.dart`).
Future<void> main() => bootstrapApp(config: AppConfig.dev);
