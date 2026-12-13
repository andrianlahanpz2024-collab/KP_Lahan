import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Компактний банер помилки синхронізації зі сховищем із кнопкою повторного запиту
class SyncErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const SyncErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF3A1A18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF6B2A26)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFFFF8A80),
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              l10n.retry,
              style: const TextStyle(
                color: Color(0xFFFF8A80),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Відображає повідомлення про помилку операції збереження або видалення
void showMutationErrorSnackBar(BuildContext context, String? message) {
  final l10n = context.l10nRead;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      backgroundColor: Colors.redAccent,
      content: Text(
        (message != null && message.trim().isNotEmpty)
            ? message
            : l10n.tr(
                'Failed to save changes. Please try again.',
                'Не вдалося зберегти зміни. Спробуйте ще раз.',
              ),
      ),
    ),
  );
}

/// Банер статусу гібридного офлайн-режиму з кнопкою синхронізації у хмару
class OfflinePendingSyncBanner extends StatelessWidget {
  final int pendingCount;
  final bool isSyncing;
  final VoidCallback onSyncPressed;

  const OfflinePendingSyncBanner({
    super.key,
    required this.pendingCount,
    required this.isSyncing,
    required this.onSyncPressed,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1F271A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF49622F)),
      ),
      child: Row(
        children: [
          Icon(
            isSyncing ? Icons.cloud_sync_rounded : Icons.cloud_off_rounded,
            color: AppColors.primary,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isSyncing
                  ? l10n.tr(
                      'Syncing offline data to cloud...',
                      'Синхронізація офлайн-даних у хмару...',
                    )
                  : l10n.tr(
                      'Saved offline ($pendingCount pending) · Will upload when online',
                      'Збережено офлайн (в черзі: $pendingCount) · Вивантажиться з інтернетом',
                    ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
              ),
            ),
          ),
          if (isSyncing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            )
          else
            TextButton(
              onPressed: onSyncPressed,
              child: Text(
                l10n.tr('Sync', 'Синхр.'),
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
}
