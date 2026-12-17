import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

enum AppButtonVariant { login, primaryAction, secondary }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primaryAction,
    this.isLoading = false,
    this.trailingIcon,
    this.minimumHeight,
    this.labelStyle,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? trailingIcon;
  final double? minimumHeight;
  final TextStyle? labelStyle;

  bool get _enabled => onPressed != null && !isLoading;

  @override
  Widget build(BuildContext context) {
    final content = _ButtonContent(
      label: label,
      isLoading: isLoading,
      trailingIcon: trailingIcon,
      labelStyle: labelStyle,
    );

    if (variant == AppButtonVariant.secondary) {
      return OutlinedButton(
        onPressed: _enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          backgroundColor: _enabled
              ? AppColors.pageBackground
              : AppColors.surface,
          foregroundColor: _enabled
              ? AppColors.brandPrimary
              : AppColors.textSecondary,
          side: const BorderSide(color: AppColors.border),
          minimumSize: Size.fromHeight(minimumHeight ?? 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: AppSpacing.small,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
          ),
        ),
        child: content,
      );
    }

    final isLogin = variant == AppButtonVariant.login;
    final radius = isLogin ? AppRadius.capsule : AppRadius.button;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: _enabled ? AppGradients.primaryAction : null,
        color: _enabled ? null : AppColors.disabledAction,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ElevatedButton(
        onPressed: _enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: _enabled ? AppColors.surface : AppColors.darkNavy,
          disabledForegroundColor: AppColors.darkNavy,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          minimumSize: Size.fromHeight(minimumHeight ?? (isLogin ? 56 : 48)),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: AppSpacing.small,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: content,
      ),
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.isLoading,
    required this.trailingIcon,
    required this.labelStyle,
  });

  final String label;
  final bool isLoading;
  final IconData? trailingIcon;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final foregroundColor =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onPrimary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          Semantics(
            label: 'Memuat',
            liveRegion: true,
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foregroundColor,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.small),
        ],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: labelStyle),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: AppSpacing.small),
          Icon(trailingIcon, size: 16),
        ],
      ],
    );
  }
}
