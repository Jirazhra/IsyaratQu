import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import 'auth_page_widgets.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onStart, required this.onLogin});

  final VoidCallback onStart;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth >= 1024
              ? _buildDesktopLayout(constraints)
              : _buildScrollableLayout(constraints),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout(BoxConstraints constraints) {
    final headerVerticalPadding = (constraints.maxHeight * 0.018).clamp(
      8.0,
      AppSpacing.medium,
    );
    final contentVerticalPadding = (constraints.maxHeight * 0.03).clamp(
      8.0,
      AppSpacing.large,
    );

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: headerVerticalPadding,
          ),
          child: const Align(
            alignment: Alignment.centerRight,
            child: AuthBrandLockup(),
          ),
        ),
        _buildDivider(),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.extraLarge + AppSpacing.large,
              vertical: contentVerticalPadding,
            ),
            child: Center(child: _buildMainContent()),
          ),
        ),
      ],
    );
  }

  Widget _buildScrollableLayout(BoxConstraints constraints) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.large,
                vertical: AppSpacing.medium,
              ),
              child: const Align(
                alignment: Alignment.centerRight,
                child: AuthBrandLockup(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.large),
              child: Divider(
                color: AppColors.disabledAction,
                thickness: 2,
                height: 2,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.extraLarge + AppSpacing.large,
                vertical: AppSpacing.large,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.large),
                        child: _WelcomeMessage(
                          onStart: onStart,
                          onLogin: onLogin,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 7,
                      child: Semantics(
                        image: true,
                        label: 'Lumi si kucing dan Mimi si kunang-kunang belajar bersama.',
                        child: Image.asset(
                          'assets/character/maskot/homepage1.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.large),
      child: Divider(color: AppColors.disabledAction, thickness: 2, height: 2),
    );
  }

  Widget _buildMainContent() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1440),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.large),
              child: _WelcomeMessage(onStart: onStart, onLogin: onLogin),
            ),
          ),
          Expanded(
            flex: 7,
            child: Semantics(
              image: true,
              label:
                  'Lumi si kucing dan Mimi si kunang-kunang belajar bersama.',
              child: Image.asset(
                'assets/character/maskot/homepage1.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeMessage extends StatelessWidget {
  const _WelcomeMessage({required this.onStart, required this.onLogin});

  final VoidCallback onStart;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Yuk, Belajar\nAl-Qur’an\nIsyarat!',
          style: theme.textTheme.displayMedium?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            height: 1.08,
          ),
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        Text(
          'Kenali huruf dan pelajari isyaratnya dengan metode kitabah bersama Lumi dan Mimi.',
          style: theme.textTheme.titleLarge?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        LayoutBuilder(
          builder: (context, constraints) {
            final desktopButton = constraints.maxWidth >= 360;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 370),
                child: SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    label: 'Mulai Belajar',
                    variant: AppButtonVariant.login,
                    minimumHeight: desktopButton ? 80 : 56,
                    labelStyle: desktopButton
                        ? theme.textTheme.titleLarge?.copyWith(
                            fontSize: 24,
                            color: AppColors.surface,
                            fontWeight: FontWeight.w700,
                          )
                        : null,
                    onPressed: onStart,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Sudah punya akun? ', style: theme.textTheme.titleMedium),
            TextButton(onPressed: onLogin, child: const Text('Masuk')),
          ],
        ),
      ],
    );
  }
}
