import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';
import '../auth/auth_api.dart';
import 'auth_illustration_panel.dart';
import 'auth_page_background.dart';
import 'auth_page_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.api,
    this.successMessage,
    required this.onBack,
    required this.onRegister,
    required this.onAuthenticated,
  });

  final AuthApi api;
  final String? successMessage;
  final VoidCallback onBack;
  final VoidCallback onRegister;
  final ValueChanged<AuthSession> onAuthenticated;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final session = await widget.api.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (mounted) widget.onAuthenticated(session);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } on Object {
      if (mounted) {
        setState(() {
          _errorMessage = 'Login belum berhasil. Silakan coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuthPageBackground(
        showLandscape: true,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 1024
                ? _buildDesktopLayout(constraints)
                : _buildScrollableLayout(constraints),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout(BoxConstraints constraints) {
    final compact = constraints.maxHeight < 960;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: AppSpacing.small,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const AuthBrandLockup(),
              AuthBackButton(onPressed: _isSubmitting ? null : widget.onBack),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.large),
          child: AuthPageDivider(),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, bodyConstraints) {
              final width = (bodyConstraints.maxWidth - 80).clamp(0.0, 1358.0);
              return Center(
                child: SizedBox(
                  width: width,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: compact ? 8 : 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(
                          flex: 13,
                          child: AuthIllustrationPanel(loginComposition: true),
                        ),
                        const SizedBox(width: AppSpacing.large),
                        Expanded(
                          flex: 10,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 600),
                              child: _LoginFormCard(
                                compact: compact,
                                desktopLayout: true,
                                helperInCard: true,
                                formKey: _formKey,
                                usernameController: _usernameController,
                                passwordController: _passwordController,
                                isSubmitting: _isSubmitting,
                                errorMessage: _errorMessage,
                                successMessage: widget.successMessage,
                                onSubmit: _submit,
                                onRegister: widget.onRegister,
                              ),
                            ),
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
  }

  Widget _buildScrollableLayout(BoxConstraints constraints) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: AppSpacing.medium,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const AuthBrandLockup(),
                  TextButton.icon(
                    onPressed: _isSubmitting ? null : widget.onBack,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Kembali'),
                  ),
                ],
              ),
              const Divider(
                color: AppColors.disabledAction,
                thickness: 2,
                height: AppSpacing.large,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.large,
                  vertical: AppSpacing.large,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1380),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        flex: 6,
                        child: SizedBox(
                          height: 680,
                          child: AuthIllustrationPanel(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.extraLarge),
                      Expanded(
                        flex: 5,
                        child: _LoginFormCard(
                          compact: false,
                          desktopLayout: false,
                          helperInCard: false,
                          formKey: _formKey,
                          usernameController: _usernameController,
                          passwordController: _passwordController,
                          isSubmitting: _isSubmitting,
                          errorMessage: _errorMessage,
                          successMessage: widget.successMessage,
                          onSubmit: _submit,
                          onRegister: widget.onRegister,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.medium),
                child: Text(
                  'Minta bantuan pendamping saat masuk, ya.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginFormCard extends StatelessWidget {
  const _LoginFormCard({
    required this.compact,
    required this.desktopLayout,
    required this.helperInCard,
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.isSubmitting,
    required this.errorMessage,
    required this.successMessage,
    required this.onSubmit,
    required this.onRegister,
  });

  final GlobalKey<FormState> formKey;
  final bool compact;
  final bool desktopLayout;
  final bool helperInCard;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final bool isSubmitting;
  final String? errorMessage;
  final String? successMessage;
  final VoidCallback onSubmit;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fieldGap = compact ? AppSpacing.small : AppSpacing.medium;
    return Container(
      padding: !desktopLayout
          ? const EdgeInsets.all(AppSpacing.extraLarge)
          : compact
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.large,
              vertical: AppSpacing.medium,
            )
          : const EdgeInsets.all(AppSpacing.extraLarge + AppSpacing.small),
      decoration: BoxDecoration(
        gradient: AppGradients.authFormSurface,
        borderRadius: BorderRadius.circular(AppRadius.dialog),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Selamat Datang Kembali!',
              style:
                  (desktopLayout
                          ? theme.textTheme.headlineLarge
                          : theme.textTheme.headlineMedium)
                      ?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.extraSmall),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 88,
                  height: AppSpacing.extraSmall,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.authCyan,
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppRadius.smallControl),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: compact ? 4 : AppSpacing.extraSmall),
            Text(
              'Yuk, lanjutkan belajar bersama Lumi dan Mimi.',
              style: theme.textTheme.bodyLarge,
            ),
            if (successMessage != null) ...[
              const SizedBox(height: AppSpacing.medium),
              AuthFormMessage(message: successMessage!, isError: false),
            ],
            SizedBox(height: compact ? 12 : AppSpacing.large),
            AppTextField(
              controller: usernameController,
              prefixIcon: Icons.person_outline,
              label: 'Nama Pengguna',
              labelAbove: desktopLayout,
              hintText: 'Masukkan nama pengguna',
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              enabled: !isSubmitting,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Nama pengguna perlu diisi.'
                  : null,
              compact: compact,
            ),
            SizedBox(height: fieldGap),
            AppTextField(
              controller: passwordController,
              prefixIcon: Icons.lock_outline,
              label: 'Kata Sandi',
              labelAbove: desktopLayout,
              hintText: 'Masukkan kata sandi',
              isPassword: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              enabled: !isSubmitting,
              onFieldSubmitted: (_) => onSubmit(),
              validator: (value) => value == null || value.isEmpty
                  ? 'Kata sandi perlu diisi.'
                  : null,
              compact: compact,
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: AppSpacing.medium),
              AuthFormMessage(message: errorMessage!, isError: true),
            ],
            SizedBox(height: compact ? 12 : AppSpacing.large),
            AppButton(
              label: 'Masuk',
              variant: AppButtonVariant.login,
              minimumHeight: desktopLayout ? 60 : null,
              labelStyle: desktopLayout
                  ? theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.surface,
                      fontWeight: FontWeight.w700,
                    )
                  : null,
              isLoading: isSubmitting,
              onPressed: isSubmitting ? null : onSubmit,
            ),
            SizedBox(height: compact ? 0 : AppSpacing.medium),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Belum punya akun? ', style: theme.textTheme.bodyMedium),
                TextButton(
                  onPressed: isSubmitting ? null : onRegister,
                  child: const Text('Daftar'),
                ),
              ],
            ),
            if (helperInCard) ...[
              SizedBox(height: compact ? 0 : AppSpacing.extraSmall),
              Center(
                child: Text(
                  'Minta bantuan pendamping saat masuk, ya.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
