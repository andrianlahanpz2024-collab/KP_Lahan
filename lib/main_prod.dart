import 'config/app_config.dart';
import 'main.dart';

/// Точка входу для prod-конфігурації (`flutter run --flavor prod -t lib/main_prod.dart`).
Future<void> main() => bootstrapApp(config: AppConfig.prod);
