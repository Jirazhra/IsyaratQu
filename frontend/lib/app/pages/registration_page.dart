import 'dart:convert';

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

class RegistrationPage extends StatefulWidget {
  const RegistrationPage({
    super.key,
    required this.api,
    required this.onLogin,
    required this.onBack,
    required this.onRegistered,
  });

  final AuthApi api;
  final VoidCallback onLogin;
  final VoidCallback onBack;
  final ValueChanged<RegistrationReceipt> onRegistered;

  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final receipt = await widget.api.register(
        displayName: _displayNameController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (mounted) widget.onRegistered(receipt);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } on Object {
      if (mounted) {
        setState(() {
          _errorMessage = 'Registrasi belum berhasil. Silakan coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String? _validateDisplayName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Nama tampilan perlu diisi.';
    if (name.runes.length > 100) return 'Maksimal 100 karakter.';
    return null;
  }

  String? _validateUsername(String? value) {
    final username = value?.trim() ?? '';
    if (username.isEmpty) return 'Nama pengguna perlu diisi.';
    if (username.length < 3 || username.length > 50) {
      return 'Gunakan 3 sampai 50 karakter.';
    }
    if (!RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(username)) {
      return 'Gunakan huruf, angka, titik, garis bawah, atau tanda hubung.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Kata sandi perlu diisi.';
    if (password.runes.length < 8) return 'Minimal 8 karakter.';
    if (utf8.encode(password).length > 72) {
      return 'Kata sandi terlalu panjang.';
    }
    return null;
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
    final compact = constraints.maxHeight < 820;
    final horizontalPadding = constraints.maxWidth < 1200 ? 24.0 : 42.0;
    final contentWidth = constraints.maxWidth - horizontalPadding * 2;
    final headerHeight = compact ? 58.0 : 68.0;
    final gap = constraints.maxWidth < 1200 ? 20.0 : 40.0;
    final verticalPadding = compact ? 8.0 : 24.0;
    final sectionGap = compact ? 10.0 : 18.0;
    final contentHeight =
        constraints.maxHeight - verticalPadding - headerHeight - 3 - sectionGap;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        compact ? 4 : 12,
        horizontalPadding,
        compact ? 4 : 12,
      ),
      child: Column(
        children: [
          SizedBox(
            height: headerHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const AuthBrandLockup(),
                AuthBackButton(onPressed: widget.onBack),
              ],
            ),
          ),
          const AuthPageDivider(),
          SizedBox(height: compact ? 10 : 18),
          SizedBox(
            width: contentWidth,
            height: contentHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 10,
                  child: SizedBox(
                    height: contentHeight,
                    child: const AuthIllustrationPanel(
                      fitViewport: true,
                      registrationComposition: true,
                    ),
                  ),
                ),
                SizedBox(width: gap),
                Expanded(
                  flex: 10,
                  child: _RegistrationFormCard(
                    compact: compact,
                    desktopLayout: true,
                    formKey: _formKey,
                    displayNameController: _displayNameController,
                    usernameController: _usernameController,
                    passwordController: _passwordController,
                    confirmationController: _confirmationController,
                    isSubmitting: _isSubmitting,
                    errorMessage: _errorMessage,
                    onSubmit: _submit,
                    onLogin: widget.onLogin,
                    onBack: widget.onBack,
                    validateDisplayName: _validateDisplayName,
                    validateUsername: _validateUsername,
                    validatePassword: _validatePassword,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColumns(double width) {
    return SizedBox(
      width: width,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            flex: 6,
            child: SizedBox(height: 680, child: AuthIllustrationPanel()),
          ),
          const SizedBox(width: AppSpacing.extraLarge),
          Expanded(
            flex: 5,
            child: _RegistrationFormCard(
              compact: false,
              desktopLayout: false,
              formKey: _formKey,
              displayNameController: _displayNameController,
              usernameController: _usernameController,
              passwordController: _passwordController,
              confirmationController: _confirmationController,
              isSubmitting: _isSubmitting,
              errorMessage: _errorMessage,
              onSubmit: _submit,
              onLogin: widget.onLogin,
              onBack: widget.onBack,
              validateDisplayName: _validateDisplayName,
              validateUsername: _validateUsername,
              validatePassword: _validatePassword,
            ),
          ),
        ],
      ),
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
              const Align(
                alignment: Alignment.centerLeft,
                child: AuthBrandLockup(),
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
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _buildColumns(constraints.maxWidth),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegistrationFormCard extends StatelessWidget {
  const _RegistrationFormCard({
    required this.compact,
    required this.desktopLayout,
    required this.formKey,
    required this.displayNameController,
    required this.usernameController,
    required this.passwordController,
    required this.confirmationController,
    required this.isSubmitting,
    required this.errorMessage,
    required this.onSubmit,
    required this.onLogin,
    required this.onBack,
    required this.validateDisplayName,
    required this.validateUsername,
    required this.validatePassword,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController displayNameController;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController confirmationController;
  final bool isSubmitting;
  final String? errorMessage;
  final VoidCallback onSubmit;
  final VoidCallback onLogin;
  final VoidCallback onBack;
  final FormFieldValidator<String> validateDisplayName;
  final FormFieldValidator<String> validateUsername;
  final FormFieldValidator<String> validatePassword;
  final bool compact;
  final bool desktopLayout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = this.compact;
    final cardPadding = !desktopLayout
        ? AppSpacing.extraLarge
        : compact
        ? 10.0
        : AppSpacing.extraLarge + AppSpacing.small;
    final fieldGap = compact ? 2.0 : 12.0;
    return Container(
      padding: !desktopLayout
          ? const EdgeInsets.all(AppSpacing.extraLarge)
          : compact
          ? EdgeInsets.all(cardPadding)
          : const EdgeInsets.fromLTRB(
              AppSpacing.extraLarge + AppSpacing.small,
              AppSpacing.extraLarge,
              AppSpacing.extraLarge + AppSpacing.small,
              AppSpacing.extraSmall,
            ),
      decoration: BoxDecoration(
        gradient: desktopLayout ? AppGradients.authFormSurface : null,
        color: desktopLayout ? null : AppColors.contentCanvas,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: desktopLayout
            ? Border.all(color: AppColors.authSky, width: 1.5)
            : null,
        boxShadow: desktopLayout
            ? [
                BoxShadow(
                  color: AppColors.darkNavy.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (desktopLayout) ...[
              SizedBox(height: compact ? 0 : 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      'Buat Akun Kamu Yuk!',
                      style:
                          (compact
                                  ? theme.textTheme.headlineMedium
                                  : theme.textTheme.headlineLarge)
                              ?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: compact ? 26 : 34,
                              ),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: AppSpacing.small),
                    ExcludeSemantics(
                      child: Image.asset(
                        'assets/character/ikon/Stiker buku · aksen kuis.jpg',
                        width: 58,
                        height: 58,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ],
              ),
              Container(
                width: 76,
                height: 4,
                margin: const EdgeInsets.only(top: AppSpacing.extraSmall),
                decoration: BoxDecoration(
                  color: AppColors.authCyan,
                  borderRadius: BorderRadius.circular(AppRadius.capsule),
                ),
              ),
            ] else
              Text(
                'Buat Akun Kamu Yuk!',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            SizedBox(height: compact ? 0 : AppSpacing.extraSmall + 2),
            Text(
              'Minta bantuan pendamping untuk mengisi, ya.',
              style:
                  (desktopLayout
                          ? theme.textTheme.bodyLarge
                          : theme.textTheme.bodyMedium)
                      ?.copyWith(color: AppColors.textSecondary),
            ),
            SizedBox(height: compact ? 0 : AppSpacing.medium),
            AppTextField(
              controller: displayNameController,
              label: 'Nama Tampilan',
              labelAbove: desktopLayout,
              hintText: 'Contoh: Naya',
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              prefixIcon: desktopLayout ? Icons.person_outline : null,
              enabled: !isSubmitting,
              validator: validateDisplayName,
              compact: compact || desktopLayout,
            ),
            SizedBox(height: fieldGap),
            AppTextField(
              controller: usernameController,
              label: 'Nama Pengguna',
              labelAbove: desktopLayout,
              hintText: 'Buat nama pengguna',
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newUsername],
              prefixIcon: desktopLayout ? Icons.person_outline : null,
              enabled: !isSubmitting,
              validator: validateUsername,
              compact: compact || desktopLayout,
            ),
            SizedBox(height: fieldGap),
            AppTextField(
              controller: passwordController,
              label: 'Kata Sandi',
              labelAbove: desktopLayout,
              hintText: 'Masukkan kata sandi',
              isPassword: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              prefixIcon: desktopLayout ? Icons.lock_outline : null,
              enabled: !isSubmitting,
              validator: validatePassword,
              compact: compact || desktopLayout,
            ),
            SizedBox(height: fieldGap),
            AppTextField(
              controller: confirmationController,
              label: 'Konfirmasi Kata Sandi',
              labelAbove: desktopLayout,
              hintText: 'Ulangi kata sandi',
              isPassword: true,
              textInputAction: TextInputAction.done,
              prefixIcon: desktopLayout ? Icons.lock_outline : null,
              enabled: !isSubmitting,
              onFieldSubmitted: (_) => onSubmit(),
              validator: (value) => value != passwordController.text
                  ? 'Kata sandi belum sama.'
                  : null,
              compact: compact || desktopLayout,
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: AppSpacing.medium),
              AuthFormMessage(message: errorMessage!, isError: true),
            ],
            SizedBox(height: compact ? 0 : AppSpacing.large),
            AppButton(
              label: 'Daftar',
              variant: desktopLayout
                  ? AppButtonVariant.login
                  : AppButtonVariant.primaryAction,
              minimumHeight: desktopLayout ? 56 : null,
              labelStyle: desktopLayout
                  ? theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.surface,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    )
                  : null,
              isLoading: isSubmitting,
              onPressed: isSubmitting ? null : onSubmit,
            ),
            SizedBox(height: compact ? 0 : AppSpacing.small),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Sudah punya akun? ', style: theme.textTheme.bodyMedium),
                TextButton(
                  onPressed: isSubmitting ? null : onLogin,
                  child: const Text('Masuk'),
                ),
              ],
            ),
            Center(
              child: TextButton(
                onPressed: isSubmitting ? null : onBack,
                child: const Text('Kembali ke Halaman Awal'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
