import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';

/// Модальне вікно відновлення пароля через AuthProvider
class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => const ForgotPasswordSheet(),
    );
  }

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _onSendReset() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.sendPasswordResetEmail(
      email: _emailController.text.trim(),
    );
    if (!mounted) return;
    final l10n = context.l10nRead;
    if (success) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceInput,
          content: Text(
            l10n.tr(
              'Reset link sent to your email!',
              'Посилання для скидання надіслано на пошту!',
            ),
            style: const TextStyle(color: AppColors.primary),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            auth.errorMessage ??
                l10n.tr('Reset password error', 'Помилка скидання пароля'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isLoading = context.watch<AuthProvider>().isLoading;

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 16,
        bottom: bottomInset + 32,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Індикатор перетягування
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            // Іконка замка
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: Color(0x1F5CF362),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_reset_rounded,
                color: AppColors.primary,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.tr('Reset Password', 'Скинути пароль'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.tr(
                'Enter the email associated with your account and we will send a password reset link.',
                'Введіть пошту, прив’язану до акаунта, і ми надішлемо посилання для скидання пароля.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            CustomTextField(
              label: l10n.tr('Email Address', 'Ел. пошта'),
              hintText: 'alex.morgan@email.com',
              controller: _emailController,
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: (v) => Validators.validateEmail(v, isUk: l10n.isUk),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              text: l10n.tr('Send Reset Link', 'Надіслати посилання'),
              icon: Icons.send_rounded,
              isLoading: isLoading,
              onPressed: isLoading ? null : _onSendReset,
            ),
          ],
        ),
      ),
    );
  }
}
