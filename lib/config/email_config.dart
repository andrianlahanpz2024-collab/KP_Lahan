/// Конфігурація сервісу автоматичного email-інформування про критичний знос (FR-22).
///
/// Підтримує два безкоштовні сценарії без Firebase Blaze:
/// 1) REST Webhook / Supabase Edge Function / Resend Proxy (`EMAIL_WEBHOOK_URL`),
/// 2) EmailJS REST API (`EMAILJS_SERVICE_ID`, `EMAILJS_TEMPLATE_ID`, `EMAILJS_PUBLIC_KEY`).
class EmailConfig {
  EmailConfig._();

  /// URL серверного webhook або Supabase Edge Function для відправки листів
  static const String webhookUrl = String.fromEnvironment(
    'EMAIL_WEBHOOK_URL',
    defaultValue: '',
  );

  /// Необов’язковий Bearer-токен авторизації для webhook
  static const String webhookBearerToken = String.fromEnvironment(
    'EMAIL_WEBHOOK_TOKEN',
    defaultValue: '',
  );

  /// Параметри EmailJS REST API (https://api.emailjs.com/api/v1.0/email/send)
  static const String emailJsServiceId = String.fromEnvironment(
    'EMAILJS_SERVICE_ID',
    defaultValue: '',
  );

  static const String emailJsTemplateId = String.fromEnvironment(
    'EMAILJS_TEMPLATE_ID',
    defaultValue: '',
  );

  static const String emailJsPublicKey = String.fromEnvironment(
    'EMAILJS_PUBLIC_KEY',
    defaultValue: '',
  );

  static bool get hasWebhook => webhookUrl.trim().isNotEmpty;

  static bool get hasEmailJs =>
      emailJsServiceId.trim().isNotEmpty &&
      emailJsTemplateId.trim().isNotEmpty &&
      emailJsPublicKey.trim().isNotEmpty;

  static bool get isConfigured => hasWebhook || hasEmailJs;
}
