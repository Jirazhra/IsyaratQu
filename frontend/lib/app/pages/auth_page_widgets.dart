import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

class AuthPageDivider extends StatelessWidget {
  const AuthPageDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 3,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppGradients.authHeaderRule),
      ),
    );
  }
}

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.brandPrimary,
        backgroundColor: AppColors.surface.withValues(alpha: 0.92),
        side: const BorderSide(color: AppColors.authSky, width: 1.5),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.large),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.capsule)),
        ),
      ),
    );
  }
}

class AuthBrandLockup extends StatelessWidget {
  const AuthBrandLockup({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'IsyaratQu, belajar Al-Qur’an lewat isyarat',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const ImageIcon(
              AssetImage('assets/character/ikon/belajar.png'),
              color: AppColors.surface,
              size: 32,
            ),
          ),
          const SizedBox(width: AppSpacing.small),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  children: const [
                    TextSpan(text: 'Isyarat'),
                    TextSpan(
                      text: 'Qu',
                      style: TextStyle(color: AppColors.brandPrimary),
                    ),
                  ],
                ),
              ),
              Text(
                'Belajar Al-Qur’an lewat isyarat',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AuthFormMessage extends StatelessWidget {
  const AuthFormMessage({
    super.key,
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: message,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: isError ? AppColors.error : AppColors.brandPrimary,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.small),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: isError ? AppColors.error : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
