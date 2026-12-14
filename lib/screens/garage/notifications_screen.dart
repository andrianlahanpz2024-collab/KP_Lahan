import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import 'bike_health_screen.dart';

/// Екран журналу сповіщень про знос компонентів та статус email-інформування (FR-21, FR-22).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  void _onGoBack(BuildContext context) {
    if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openTargetComponent(
    BuildContext context,
    GarageProvider provider,
    AppNotificationModel notif,
  ) async {
    await provider.markNotificationAsRead(notif.id);
    if (!context.mounted) return;
    final bikeId = notif.bikeId;
    if (bikeId == null || bikeId.isEmpty || provider.getBikeById(bikeId) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1F2721),
          content: Text(
            context.l10nRead.tr(
              'Linked bicycle is no longer in your garage.',
              'Пов’язаного велосипеда більше немає в гаражі.',
            ),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BikeHealthScreen(
          bikeId: bikeId,
          initialComponentId: notif.componentId,
        ),
      ),
    );
  }

  Future<void> _retryEmailDelivery(
    BuildContext context,
    GarageProvider provider,
  ) async {
    final l10n = context.l10nRead;
    if (!provider.emailNotificationsEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF3E2916),
          content: Text(
            l10n.tr(
              'Enable "Email notifications" in Settings first.',
              'Спочатку увімкніть «Сповіщення на пошту» в Налаштуваннях.',
            ),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      return;
    }
    final created = await provider.evaluateWearAlerts(forceEmailRetry: true);
    if (!context.mounted) return;
    final anySent = created.any((n) => n.emailSent);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            anySent ? const Color(0xFF193822) : const Color(0xFF232B25),
        content: Text(
          anySent
              ? l10n.tr(
                  'Critical wear email sent and logged.',
                  'Лист про критичний знос надіслано та зафіксовано.',
                )
              : l10n.tr(
                  'Wear check completed and logged.',
                  'Перевірку зносу виконано та зафіксовано в журналі.',
                ),
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  void _showEmailPreviewDialog(
    BuildContext context,
    GarageProvider provider,
    AppNotificationModel notif,
  ) {
    final l10n = context.l10nRead;
    final bikeId = notif.bikeId ?? '';
    final preview = provider.buildCriticalEmailPreviewForBike(bikeId);
    final recipient = (preview?.recipientEmail.isNotEmpty ?? false)
        ? preview!.recipientEmail
        : (provider.recipientEmail.isNotEmpty
            ? provider.recipientEmail
            : l10n.tr('Not specified in profile', 'Не вказано у профілі'));
    final subject = preview?.subject ?? notif.title;
    final body = preview?.plainText ?? notif.message;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: Text(
          l10n.tr('Critical Wear Email Report', 'Шаблон email про знос'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${l10n.tr('To', 'Кому')}: $recipient',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${l10n.tr('Subject', 'Тема')}: $subject',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Divider(color: Color(0xFF253027), height: 18),
              Text(
                body,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              l10n.tr('Close', 'Закрити'),
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onGoBack(context);
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              _onGoBack(context),
          const SingleActivator(LogicalKeyboardKey.goBack): () =>
              _onGoBack(context),
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Consumer<GarageProvider>(
              builder: (context, provider, _) {
                final l10n = context.l10n;
                final items = provider.notifications;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                      child: Row(
                        children: [
                          Material(
                            color: AppColors.surfaceInput,
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: () => _onGoBack(context),
                              customBorder: const CircleBorder(),
                              child: const SizedBox(
                                width: 42,
                                height: 42,
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  color: AppColors.textPrimary,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.tr(
                                    'Wear Alerts & Log',
                                    'Сповіщення та журнал',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  l10n.tr(
                                    'Push reminders & email dispatch log',
                                    'Push-нагадування та статус email-розсилки',
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (provider.unreadNotificationsCount > 0)
                            TextButton(
                              onPressed: provider.markAllNotificationsRead,
                              child: Text(
                                l10n.tr('Read all', 'Прочитати'),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _retryEmailDelivery(context, provider),
                              icon: const Icon(
                                Icons.mark_email_read_outlined,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              label: Text(
                                l10n.tr(
                                  'Check Wear & Send Email',
                                  'Перевірити знос / надіслати email',
                                ),
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: const Color(0xFF141E17),
                                side: const BorderSide(color: Color(0xFF284830)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.notifications_none_rounded,
                                      size: 46,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      l10n.tr(
                                        'No maintenance notifications yet',
                                        'Поки немає сповіщень про знос',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      l10n.tr(
                                        'Alerts appear here when tracked components drop below 30% or 10%.',
                                        'Сповіщення з’являться тут, коли ресурс деталей знизиться нижче 30% або 10%.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
                              itemCount: items.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final notif = items[index];
                                final isCritical =
                                    notif.type == 'wear_critical';
                                final accent = isCritical
                                    ? const Color(0xFFFF5A5A)
                                    : const Color(0xFFE68A35);
                                final badgeBg = isCritical
                                    ? const Color(0xFF3A1818)
                                    : const Color(0xFF3E2916);

                                return Dismissible(
                                  key: ValueKey(notif.id),
                                  direction: DismissDirection.endToStart,
                                  onDismissed: (_) =>
                                      provider.deleteNotification(notif.id),
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 20),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF3E1C19),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: Color(0xFFFF5A5A),
                                    ),
                                  ),
                                  child: InkWell(
                                    onTap: () => _openTargetComponent(
                                      context,
                                      provider,
                                      notif,
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: notif.isRead
                                            ? const Color(0xFF141815)
                                            : const Color(0xFF172119),
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: notif.isRead
                                              ? const Color(0xFF232B25)
                                              : accent.withValues(alpha: 0.6),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 34,
                                                height: 34,
                                                decoration: BoxDecoration(
                                                  color: badgeBg,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                  isCritical
                                                      ? Icons.warning_rounded
                                                      : Icons.build_outlined,
                                                  color: accent,
                                                  size: 18,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  notif.title,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              if (!notif.isRead)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration: BoxDecoration(
                                                    color: accent,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            notif.message,
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12.5,
                                              height: 1.4,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: double.infinity,
                                            child: Wrap(
                                              alignment:
                                                  WrapAlignment.spaceBetween,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              spacing: 8,
                                              runSpacing: 6,
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: notif.emailSent
                                                        ? const Color(0xFF193822)
                                                        : const Color(0xFF1D241E),
                                                    borderRadius:
                                                        BorderRadius.circular(10),
                                                  ),
                                                  child: Text(
                                                    notif.emailSent
                                                        ? l10n.tr(
                                                            'Email sent',
                                                            'Email надіслано',
                                                          )
                                                        : (isCritical
                                                            ? l10n.tr(
                                                                'Email not sent',
                                                                'Email не надіслано',
                                                              )
                                                            : l10n.tr(
                                                                'Push alert',
                                                                'Push-сповіщення',
                                                              )),
                                                    style: TextStyle(
                                                      color: notif.emailSent
                                                          ? AppColors.primary
                                                          : AppColors
                                                              .textSecondary,
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                Wrap(
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  children: [
                                                    if (isCritical)
                                                      TextButton(
                                                        onPressed: () =>
                                                            _showEmailPreviewDialog(
                                                          context,
                                                          provider,
                                                          notif,
                                                        ),
                                                        style: TextButton.styleFrom(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 4,
                                                          ),
                                                          minimumSize: Size.zero,
                                                          tapTargetSize:
                                                              MaterialTapTargetSize
                                                                  .shrinkWrap,
                                                        ),
                                                        child: Text(
                                                          l10n.tr(
                                                            'Email preview',
                                                            'Текст листа',
                                                          ),
                                                          style: const TextStyle(
                                                            color: AppColors
                                                                .textSecondary,
                                                            fontSize: 12,
                                                          ),
                                                        ),
                                                      ),
                                                    TextButton(
                                                      onPressed: () =>
                                                          _openTargetComponent(
                                                        context,
                                                        provider,
                                                        notif,
                                                      ),
                                                      style: TextButton.styleFrom(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 4,
                                                        ),
                                                        minimumSize: Size.zero,
                                                        tapTargetSize:
                                                            MaterialTapTargetSize
                                                                .shrinkWrap,
                                                      ),
                                                      child: Text(
                                                        l10n.tr(
                                                          'View Component',
                                                          'До деталі',
                                                        ),
                                                        style: const TextStyle(
                                                          color: AppColors.primary,
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
