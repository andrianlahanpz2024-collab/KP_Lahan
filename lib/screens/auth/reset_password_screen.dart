import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import 'login_screen.dart';

/// Екран відновлення пароля (Reset Password) через AuthProvider
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  bool _isSuccessVisible = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _onSendResetLink() async {
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final email = _emailController.text.trim();
    final auth = context.read<AuthProvider>();

    final success = await auth.sendPasswordResetEmail(email: email);
    if (!mounted) return;

    if (success) {
      setState(() {
        _isSuccessVisible = true;
      });
    } else {
      final l10n = context.l10nRead;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ??
                l10n.tr('Reset password error', 'Помилка скидання пароля'),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isLoading = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Верхня панель: кругла кнопка "Назад" та заголовок "Reset Password"
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceInput,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.textPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    l10n.tr('Reset Password', 'Скидання пароля'),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 42),

              // 2. Зелена плашка з іконкою листа
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2E5CF362),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.mail_outline_rounded,
                    color: Colors.black,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // 3. Заголовок "Forgot your password?"
              Text(
                l10n.tr('Forgot your password?', 'Забули пароль?'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),

              // 4. Опис
              Text(
                l10n.tr(
                  'Enter your registered email address and we will\nsend you a link to reset your password.',
                  'Введіть вашу електронну пошту, і ми надішлемо\nпосилання для відновлення пароля.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 38),

              // 5. Поле вводу Email з валідацією
              Form(
                key: _formKey,
                autovalidateMode: _autovalidateMode,
                child: CustomTextField(
                  label: l10n.tr('Email address', 'Ел. пошта'),
                  hintText: 'alex.morgan@email.com',
                  controller: _emailController,
                  prefixIcon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) =>
                      Validators.validateEmail(v, isUk: l10n.isUk),
                ),
              ),
              const SizedBox(height: 20),

              // 6. Кнопка "Send Reset Link"
              PrimaryButton(
                text: l10n.tr('Send Reset Link', 'Надіслати посилання'),
                icon: Icons.send_rounded,
                isLoading: isLoading,
                onPressed: isLoading ? null : _onSendResetLink,
              ),
              const SizedBox(height: 20),

              // 7. Повідомлення про успішне відправлення
              if (_isSuccessVisible)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 14.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF132017),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF1F3D28),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFFBAC5BC),
                              height: 1.35,
                            ),
                            children: [
                              TextSpan(
                                text: l10n.tr(
                                  'Check your inbox! ',
                                  'Перевірте пошту! ',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              TextSpan(
                                text: l10n.tr(
                                  'We\'ve sent password\nreset instructions to your email.',
                                  'Ми надіслали інструкції\nдля скидання пароля.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              SizedBox(height: _isSuccessVisible ? 40 : 80),

              // 8. Посилання "Back to Sign In" внизу екрана
              GestureDetector(
                onTap: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const LoginScreen(),
                      ),
                    );
                  }
                },
                child: Text(
                  l10n.tr('Back to Sign In', 'Повернутися до входу'),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
