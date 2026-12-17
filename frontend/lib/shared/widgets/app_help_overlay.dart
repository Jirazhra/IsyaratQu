import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'app_button.dart';

class AppHelpOverlay extends StatelessWidget {
  const AppHelpOverlay.home({
    super.key,
    required this.title,
    required this.message,
    required this.onClose,
    this.isVisible = true,
  }) : _kind = _HelpOverlayKind.home,
       _onAction = null,
       actionLabel = null;

  const AppHelpOverlay.learning({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required VoidCallback actionCallback,
    required this.onClose,
    this.isVisible = true,
  }) : _kind = _HelpOverlayKind.learning,
       _onAction = actionCallback;

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? _onAction;
  final VoidCallback onClose;
  final bool isVisible;
  final _HelpOverlayKind _kind;

  @override
  Widget build(BuildContext context) {
    if (!isVisible) {
      return const SizedBox.shrink();
    }

    final isHome = _kind == _HelpOverlayKind.home;
    final illustration = isHome
        ? 'assets/character/maskot/LuMimikir.png'
        : 'assets/character/maskot/Mimimikir.png';

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isHome ? 454 : 504),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.helpOverlay,
          borderRadius: BorderRadius.circular(AppRadius.popup),
          border: Border.all(color: AppColors.cyanBlue),
          boxShadow: [
            BoxShadow(
              color: AppColors.textPrimary.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.medium,
                isHome ? AppSpacing.small : AppSpacing.extraSmall,
                56,
                isHome ? AppSpacing.small : AppSpacing.extraSmall,
              ),
              child: Row(
                children: [
                  Image.asset(
                    illustration,
                    width: isHome ? 104 : 84,
                    height: isHome ? 112 : 92,
                    fit: BoxFit.contain,
                    semanticLabel: isHome
                        ? 'Lumi, maskot kucing'
                        : 'Mimi, maskot kunang-kunang',
                  ),
                  const SizedBox(width: AppSpacing.medium),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.extraSmall),
                        Text(
                          message,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                        if (!isHome) ...[
                          const SizedBox(height: AppSpacing.small),
                          AppButton(
                            label: actionLabel!,
                            onPressed: _onAction,
                            trailingIcon: Icons.arrow_forward,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: AppSpacing.extraSmall,
              right: AppSpacing.extraSmall,
              child: IconButton(
                tooltip: 'Tutup bantuan',
                onPressed: onClose,
                style: IconButton.styleFrom(
                  foregroundColor: AppColors.brandPrimary,
                  backgroundColor: AppColors.pageBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                ),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _HelpOverlayKind { home, learning }
