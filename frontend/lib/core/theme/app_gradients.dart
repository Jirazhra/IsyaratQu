import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppGradients {
  static const authBackground = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      AppColors.authSky,
      AppColors.authCyan,
      AppColors.authBlue,
      AppColors.authDeepBlue,
    ],
    stops: [0, 0.36, 0.78, 1],
  );

  static const authFormSurface = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.surface, AppColors.pageBackground],
  );

  static const authHeaderRule = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.royalBlue, AppColors.authCyan, AppColors.leafGreen],
  );

  static const skyBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.iceBlue, AppColors.softCyan, AppColors.cyanBlue],
  );

  static const primaryAction = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.royalBlue, AppColors.deepBlue],
  );

  static const helpOverlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.warmSurface, AppColors.pageBackground],
  );

  static const landscape = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.lime, AppColors.grassGreen, AppColors.forestGreen],
  );

  static const learningLetters = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.learningLettersStart, AppColors.learningLettersEnd],
  );

  static const learningHarakat = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.learningCoral, AppColors.learningCoralDeep],
  );

  static const learningCombined = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.warmIvory, AppColors.learningGoldDeep],
  );

  static const learningReading = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.learningViolet, AppColors.learningVioletDeep],
  );
}
