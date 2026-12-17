import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

enum AppLearningStage { letters, harakat, combined, gradualReading }

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.large),
    this.onTap,
    this.semanticLabel,
  }) : stage = null;

  const AppCard.learningStage({
    super.key,
    required this.stage,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.large),
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final AppLearningStage? stage;

  Color get _backgroundColor => switch (stage) {
    AppLearningStage.letters => AppColors.stageBlue,
    AppLearningStage.harakat => AppColors.stageYellow,
    AppLearningStage.combined => AppColors.stageMint,
    AppLearningStage.gradualReading => AppColors.stageCoral,
    null => AppColors.surface,
  };

  @override
  Widget build(BuildContext context) {
    final card = Card(
      margin: EdgeInsets.zero,
      color: _backgroundColor,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );

    if (onTap == null && semanticLabel == null) {
      return card;
    }

    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      child: card,
    );
  }
}
