import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/email_config.dart';
import '../models/bike_diary_models.dart';

/// Payload системного push-сповіщення для відкриття картки конкретного компонента (FR-21).
class WearNotificationPayload {
  final String bikeId;
  final String? componentId;
  final String? notificationId;

  const WearNotificationPayload({
    required this.bikeId,
    this.componentId,
    this.notificationId,
  });

  String encode() => jsonEncode({
        'bikeId': bikeId,
        if (componentId != null && componentId!.isNotEmpty)
          'componentId': componentId,
        if (notificationId != null && notificationId!.isNotEmpty)
          'notificationId': notificationId,
      });

  static WearNotificationPayload? decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final bikeId = (decoded['bikeId'] as String?)?.trim() ?? '';
      if (bikeId.isEmpty) return null;
      return WearNotificationPayload(
        bikeId: bikeId,
        componentId: decoded['componentId'] as String?,
        notificationId: decoded['notificationId'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Абстракція диспетчера локальних push-сповіщень ОС (FR-21).
abstract class LocalPushDispatcher {
  Future<void> initialize({
    required void Function(WearNotificationPayload payload) onTap,
  });

  Future<bool> requestPermission();

  Future<void> showWearAlert({
    required int id,
    required String title,
    required String body,
    required WearNotificationPayload payload,
    bool isCritical = false,
  });
}

/// Реалізація локальних OS push-сповіщень через `flutter_local_notifications`.
class FlutterLocalPushDispatcher implements LocalPushDispatcher {
  static const String _channelId = 'maintenance_alerts';
  static const String _channelName = 'Maintenance & Wear Alerts';
  static const String _channelDescription =
      'Notifications when bicycle components reach warning or critical wear.';

  final FlutterLocalNotificationsPlugin _plugin;
  static bool _initialized = false;
  static void Function(WearNotificationPayload payload)? _onTap;

  FlutterLocalPushDispatcher({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get _isRunningInTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get _isSupportedPlatform {
    if (_isRunningInTest || kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Future<void> initialize({
    required void Function(WearNotificationPayload payload) onTap,
  }) async {
    _onTap = onTap;
    if (!_isSupportedPlatform || _initialized) return;

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      ),
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        final decoded = WearNotificationPayload.decode(response.payload);
        if (decoded != null) {
          _onTap?.call(decoded);
        }
      },
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final decoded = WearNotificationPayload.decode(
        launchDetails?.notificationResponse?.payload,
      );
      if (decoded != null) {
        _onTap?.call(decoded);
      }
    }

    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isSupportedPlatform) return true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    }
    return true;
  }

  @override
  Future<void> showWearAlert({
    required int id,
    required String title,
    required String body,
    required WearNotificationPayload payload,
    bool isCritical = false,
  }) async {
    if (!_isSupportedPlatform) return;
    if (!_initialized && _onTap != null) {
      await initialize(onTap: _onTap!);
    }

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: isCritical ? Importance.max : Importance.high,
      priority: isCritical ? Priority.max : Priority.high,
      styleInformation: BigTextStyleInformation(body),
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload.encode(),
    );
  }
}

/// Заглушка диспетчера push-сповіщень для тестів або відключених платформ.
class NoopLocalPushDispatcher implements LocalPushDispatcher {
  const NoopLocalPushDispatcher();

  @override
  Future<void> initialize({
    required void Function(WearNotificationPayload payload) onTap,
  }) async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> showWearAlert({
    required int id,
    required String title,
    required String body,
    required WearNotificationPayload payload,
    bool isCritical = false,
  }) async {}
}

/// Згенерований шаблон email-попередження про критичний знос деталей (FR-22).
class WearEmailTemplate {
  final String recipientEmail;
  final String subject;
  final String plainText;
  final String htmlBody;

  const WearEmailTemplate({
    required this.recipientEmail,
    required this.subject,
    required this.plainText,
    required this.htmlBody,
  });
}

/// Формувальник шаблону email-листа із переліком зношених деталей та порадами щодо заміни.
class WearEmailTemplateBuilder {
  const WearEmailTemplateBuilder._();

  static String adviceForComponent(
    BikeComponent component, {
    required bool isUk,
  }) {
    final lower = '${component.shortName} ${component.name}'.toLowerCase();
    if (lower.contains('chain')) {
      return isUk
          ? 'Перевірте розтяг ланцюга калібром, очистьте трансмісію та за потреби замініть ланцюг.'
          : 'Check chain stretch with a wear gauge, clean the drivetrain, and replace if worn.';
    }
    if (lower.contains('brake') || lower.contains('pad')) {
      return isUk
          ? 'Огляньте товщину фрикційного шару колодок та стан роторів; замініть колодки до повного стирання.'
          : 'Inspect brake pad thickness and rotor wear; replace pads before backing plates contact the rotor.';
    }
    if (lower.contains('tire')) {
      return isUk
          ? 'Перевірте протектор, боковини на порізи та рівень герметика; замініть покришку для безпечного зчеплення.'
          : 'Inspect tread depth, sidewalls, and tubeless sealant; replace the tire for reliable grip.';
    }
    if (lower.contains('cassette')) {
      return isUk
          ? 'Перевірте зубці касети на знос («акулячі зуби») та проскоки ланцюга під навантаженням.'
          : 'Check cassette teeth for shark-finning or chain skipping under load and plan replacement.';
    }
    if (lower.contains('fork')) {
      return isUk
          ? 'Виконайте сервіс штанів вилки, заміну мастила та перевірку сальників.'
          : 'Schedule lower-leg suspension service, oil refresh, and dust wiper seal inspection.';
    }
    return isUk
        ? 'Проведіть позачерговий огляд вузла та заплануйте сервіс або заміну в журналі ТО.'
        : 'Inspect this component carefully and log a maintenance service or replacement.';
  }

  static String _formatUsageValue(
    double kmOrHours,
    String componentUnit,
    MeasurementUnitSystem unitSystem,
  ) {
    if (componentUnit != 'km') {
      return '${kmOrHours.round()} $componentUnit';
    }
    return switch (unitSystem) {
      MeasurementUnitSystem.metricKm => '${kmOrHours.round()} km',
      MeasurementUnitSystem.metricMeters => '${(kmOrHours * 1000).round()} m',
      MeasurementUnitSystem.imperial => '${(kmOrHours * 0.621371).round()} mi',
    };
  }

  static WearEmailTemplate build({
    required String recipientEmail,
    required String displayName,
    required BikeModel bike,
    required List<BikeComponent> criticalComponents,
    MeasurementUnitSystem unitSystem = MeasurementUnitSystem.metricKm,
    bool isUk = false,
  }) {
    final rider = displayName.trim().isEmpty
        ? (isUk ? 'Велосипедисте' : 'Rider')
        : displayName.trim();
    final mileageText = _formatUsageValue(bike.mileageKm, 'km', unitSystem);
    final subject = isUk
        ? 'Bike Diary: критичний знос вузлів — ${bike.fullName}'
        : 'Bike Diary: Critical component wear alert — ${bike.fullName}';

    final textBuffer = StringBuffer()
      ..writeln(isUk ? 'Вітаємо, $rider!' : 'Hello $rider,')
      ..writeln()
      ..writeln(
        isUk
            ? 'Ваш велосипед "${bike.fullName}" (поточний пробіг: $mileageText) має вузли з критичним рівнем зносу (< 10% ресурсу):'
            : 'Your bicycle "${bike.fullName}" (current mileage: $mileageText) has components that reached critical wear (< 10% remaining):',
      )
      ..writeln();

    final htmlItems = StringBuffer();
    for (final comp in criticalComponents) {
      final usage = _formatUsageValue(comp.currentUsage, comp.unit, unitSystem);
      final limit = _formatUsageValue(comp.limit, comp.unit, unitSystem);
      final advice = adviceForComponent(comp, isUk: isUk);
      textBuffer
        ..writeln(
          '• ${comp.name}: ${comp.healthPercent}% ${isUk ? 'залишку' : 'remaining'} ($usage / $limit)',
        )
        ..writeln('  ${isUk ? 'Порада' : 'Recommendation'}: $advice')
        ..writeln();

      htmlItems.writeln(
        '<li><strong>${_escapeHtml(comp.name)}</strong>: '
        '${comp.healthPercent}% '
        '(${_escapeHtml(usage)} / ${_escapeHtml(limit)})<br>'
        '<span style="color:#555">${_escapeHtml(advice)}</span></li>',
      );
    }

    textBuffer.writeln(
      isUk
          ? 'Відкрийте вкладку «Гараж» -> «Стан і характеристики» у Bike Diary, щоб зафіксувати ТО та обнулити лічильник.'
          : 'Open Garage -> Bike Health & Specs in Bike Diary to log maintenance and reset the wear counter.',
    );

    final htmlBody = '''
<div style="font-family:sans-serif;max-width:560px;margin:0 auto;padding:16px;border:1px solid #e0e0e0;border-radius:12px;">
  <h2 style="color:#d93829;margin-top:0;">${_escapeHtml(subject)}</h2>
  <p>${_escapeHtml(isUk ? 'Вітаємо, $rider!' : 'Hello $rider,')}</p>
  <p>${_escapeHtml(isUk ? 'Пробіг велосипеда "${bike.fullName}": $mileageText' : 'Bike "${bike.fullName}" current mileage: $mileageText')}</p>
  <ul>$htmlItems</ul>
  <p style="font-size:13px;color:#444;">${_escapeHtml(isUk ? 'Після обслуговування додайте запис у Журнал ТО, щоб скинути ресурс деталей.' : 'After servicing, log a maintenance entry in Bike Diary to reset wear counters.')}</p>
</div>
''';

    return WearEmailTemplate(
      recipientEmail: recipientEmail.trim(),
      subject: subject,
      plainText: textBuffer.toString().trim(),
      htmlBody: htmlBody.trim(),
    );
  }

  static String _escapeHtml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

/// Статус спроби відправки email-сповіщення про критичний знос.
enum EmailDeliveryStatus {
  sent,
  notConfigured,
  missingRecipient,
  failed,
}

/// Результат відправки email через поштовий сервіс.
class EmailDeliveryResult {
  final bool sent;
  final EmailDeliveryStatus status;
  final String details;

  const EmailDeliveryResult({
    required this.sent,
    required this.status,
    required this.details,
  });
}

/// Абстракція сервісу відправки email-повідомлень про критичний знос (FR-22).
abstract class WearEmailSender {
  Future<EmailDeliveryResult> sendCriticalWearEmail(WearEmailTemplate template);
}

/// HTTP-клієнт відправки критичних wear-листів через Webhook або EmailJS REST API.
class HttpWearEmailSender implements WearEmailSender {
  final HttpClient Function()? httpClientFactory;

  const HttpWearEmailSender({this.httpClientFactory});

  @override
  Future<EmailDeliveryResult> sendCriticalWearEmail(
    WearEmailTemplate template,
  ) async {
    if (template.recipientEmail.trim().isEmpty) {
      return const EmailDeliveryResult(
        sent: false,
        status: EmailDeliveryStatus.missingRecipient,
        details: 'No recipient email configured in user profile.',
      );
    }

    if (!EmailConfig.isConfigured) {
      return const EmailDeliveryResult(
        sent: false,
        status: EmailDeliveryStatus.notConfigured,
        details:
            'Email gateway is not configured (set EMAIL_WEBHOOK_URL or EMAILJS_* in lib/config/email_config.dart).',
      );
    }

    final client = httpClientFactory?.call() ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);

    try {
      if (EmailConfig.hasWebhook) {
        final uri = Uri.parse(EmailConfig.webhookUrl.trim());
        final request = await client.postUrl(uri);
        request.headers.contentType = ContentType.json;
        if (EmailConfig.webhookBearerToken.trim().isNotEmpty) {
          request.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer ${EmailConfig.webhookBearerToken.trim()}',
          );
        }
        request.write(
          jsonEncode({
            'to': template.recipientEmail,
            'subject': template.subject,
            'text': template.plainText,
            'html': template.htmlBody,
          }),
        );
        final response = await request.close().timeout(const Duration(seconds: 12));
        final body = await response.transform(utf8.decoder).join();
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return EmailDeliveryResult(
            sent: true,
            status: EmailDeliveryStatus.sent,
            details: 'Email sent via webhook (${response.statusCode}).',
          );
        }
        return EmailDeliveryResult(
          sent: false,
          status: EmailDeliveryStatus.failed,
          details: 'Webhook HTTP ${response.statusCode}: $body',
        );
      }

      // EmailJS REST API
      final uri = Uri.parse('https://api.emailjs.com/api/v1.0/email/send');
      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'service_id': EmailConfig.emailJsServiceId.trim(),
          'template_id': EmailConfig.emailJsTemplateId.trim(),
          'user_id': EmailConfig.emailJsPublicKey.trim(),
          'template_params': {
            'to_email': template.recipientEmail,
            'subject': template.subject,
            'message': template.plainText,
            'html_body': template.htmlBody,
          },
        }),
      );
      final response = await request.close().timeout(const Duration(seconds: 12));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return EmailDeliveryResult(
          sent: true,
          status: EmailDeliveryStatus.sent,
          details: 'Email sent via EmailJS (${response.statusCode}).',
        );
      }
      return EmailDeliveryResult(
        sent: false,
        status: EmailDeliveryStatus.failed,
        details: 'EmailJS HTTP ${response.statusCode}: $body',
      );
    } catch (e) {
      return EmailDeliveryResult(
        sent: false,
        status: EmailDeliveryStatus.failed,
        details: 'Email delivery error: $e',
      );
    } finally {
      client.close(force: true);
    }
  }
}
