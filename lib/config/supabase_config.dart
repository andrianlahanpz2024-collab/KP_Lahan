/// Конфігурація підключення до Supabase Storage
class SupabaseConfig {
  SupabaseConfig._();

  /// Project URL із панелі Supabase (кореневий URL без /rest/v1/)
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jybwfpaglmunirznnqdb.supabase.co',
  );

  /// Publishable / anon ключ із панелі Supabase (Project Settings -> API Keys)
  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_qEnga8_xcmjFgaqpRUsmVQ_H7cvB6-G',
  );

  /// Назва публічного bucket у Supabase Storage
  static const String storageBucket = String.fromEnvironment(
    'SUPABASE_BUCKET',
    defaultValue: 'images',
  );

  static bool get isConfigured =>
      url.trim().isNotEmpty && anonKey.trim().isNotEmpty;
}
