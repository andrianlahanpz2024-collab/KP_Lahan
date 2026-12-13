import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/profile_provider.dart';

/// Екран реєстрації (Create account) з керуванням станом через AuthProvider
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onCreateAccount() async {
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    final auth = context.read<AuthProvider>();
    final profileProvider = context.read<ProfileProvider>();
    final garageProvider = context.read<GarageProvider>();
    final diaryProvider = context.read<BikeDiaryProvider>();

    final success = await auth.signUp(
      email: email,
      password: password,
      displayName: name,
    );
    if (!mounted) return;

    if (success) {
      await profileProvider.loadProfile(
        fallbackEmail: email,
        fallbackDisplayName: name,
      );
      await garageProvider.loadGarageData();
      await diaryProvider.loadAllData();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      final l10n = context.l10nRead;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            auth.errorMessage ??
                l10n.tr('Registration error', 'Помилка реєстрації'),
          ),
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
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 16),

              // Логотип
              const AppLogo(size: 78, iconSize: 44),
              const SizedBox(height: 24),

              // Заголовок і підзаголовок
              const Text(
                'Bike Diary',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.tr(
                  'Track every ride. Remember every road.',
                  'Відстежуй кожну поїздку. Пам’ятай кожну дорогу.',
                ),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 38),

              // Форма з валідацією полів
              Form(
                key: _formKey,
                autovalidateMode: _autovalidateMode,
                child: Column(
                  children: [
                    // Поле "ACCOUNT NAME"
                    CustomTextField(
                      label: l10n.tr('ACCOUNT NAME', 'ІМ’Я КОРИСТУВАЧА'),
                      hintText: 'Alex Morgan',
                      controller: _nameController,
                      validator: (v) =>
                          Validators.validateName(v, isUk: l10n.isUk),
                      prefixWidget: SizedBox(
                        width: 24,
                        height: 24,
                        child: Stack(
                          children: const [
                            Positioned(
                              left: 0,
                              top: 1,
                              child: Icon(
                                Icons.person_outline_rounded,
                                color: AppColors.textSecondary,
                                size: 20,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Icon(
                                Icons.edit,
                                color: AppColors.textSecondary,
                                size: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Поле "EMAIL"
                    CustomTextField(
                      label: l10n.tr('EMAIL', 'ЕЛ. ПОШТА'),
                      hintText: 'alex.morgan@email.com',
                      controller: _emailController,
                      prefixIcon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) =>
                          Validators.validateEmail(v, isUk: l10n.isUk),
                    ),
                    const SizedBox(height: 14),

                    // Поле "PASSWORD"
                    CustomTextField(
                      label: l10n.tr('PASSWORD', 'ПАРОЛЬ'),
                      controller: _passwordController,
                      prefixIcon: Icons.lock_outline_rounded,
                      isPassword: true,
                      validator: (v) =>
                          Validators.validatePassword(v, isUk: l10n.isUk),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Кнопка "Create account"
              PrimaryButton(
                text: l10n.tr('Create account', 'Створити акаунт'),
                icon: Icons.arrow_forward_rounded,
                isLoading: isLoading,
                onPressed: isLoading ? null : _onCreateAccount,
              ),
              const SizedBox(height: 28),

              // Навігація назад до авторизації
              GestureDetector(
                onTap: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pushReplacementNamed(context, '/');
                  }
                },
                child: Text(
                  l10n.tr(
                    'Already have an account? Sign In',
                    'Вже є акаунт? Увійти',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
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
