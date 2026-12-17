import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:isyaratqu_frontend/core/theme/app_colors.dart';
import 'package:isyaratqu_frontend/core/theme/app_gradients.dart';
import 'package:isyaratqu_frontend/core/theme/app_radius.dart';
import 'package:isyaratqu_frontend/core/theme/app_spacing.dart';
import 'package:isyaratqu_frontend/core/theme/app_theme.dart';
import 'package:isyaratqu_frontend/core/theme/app_typography.dart';

void main() {
  final theme = AppTheme.light;

  group('design tokens', () {
    test('keeps the approved representative palette values', () {
      final palette = <(Color, int)>[
        (AppColors.iceBlue, 0xFFD8F3FE),
        (AppColors.lightCyan, 0xFFC9EEFE),
        (AppColors.skyBlue, 0xFFBEEAFE),
        (AppColors.softCyan, 0xFFAEE5FC),
        (AppColors.brightSky, 0xFF9BE0FB),
        (AppColors.cyanBlue, 0xFF85D8FA),
        (AppColors.illustrationBlue, 0xFF6FB0DC),
        (AppColors.sketchBlue, 0xFF2976B7),
        (AppColors.authSky, 0xFFBFF9FD),
        (AppColors.authCyan, 0xFF23DDF4),
        (AppColors.authBlue, 0xFF04A0F7),
        (AppColors.authDeepBlue, 0xFF087AFE),
        (AppColors.royalBlue, 0xFF036AF0),
        (AppColors.deepBlue, 0xFF0549D6),
        (AppColors.navyBlue, 0xFF163357),
        (AppColors.darkNavy, 0xFF071530),
        (AppColors.lime, 0xFFC6F138),
        (AppColors.freshGreen, 0xFF8AE135),
        (AppColors.lightLime, 0xFFC6F563),
        (AppColors.grassGreen, 0xFF76E97B),
        (AppColors.leafGreen, 0xFF47CD68),
        (AppColors.forestGreen, 0xFF3EAB31),
        (AppColors.darkGreen, 0xFF285E1F),
        (AppColors.mintGreen, 0xFFA5EBB1),
        (AppColors.lavenderBlue, 0xFFA7BADF),
        (AppColors.warmOrange, 0xFFF4BC6B),
        (AppColors.creamWhite, 0xFFFAF5E9),
        (AppColors.warmIvory, 0xFFFCF5E0),
        (AppColors.bookCream, 0xFFFAEEBE),
        (AppColors.sunnyGold, 0xFFFAE587),
        (AppColors.olive, 0xFF9DAD1C),
        (AppColors.white, 0xFFFFFFFF),
        (AppColors.primaryText, 0xFF071530),
        (AppColors.secondaryHeading, 0xFF163357),
        (AppColors.bodyText, 0xFF395971),
        (AppColors.secondaryText, 0xFF607E95),
        (AppColors.cardBackground, 0xFFFFFFFF),
        (AppColors.lightBackground, 0xFFF5FAFB),
        (AppColors.softBorder, 0xFFAEE5FC),
      ];

      for (final (color, value) in palette) {
        expect(color.toARGB32(), value);
      }
      expect(AppColors.brandPrimary, AppColors.royalBlue);
      expect(AppColors.actionBlue, AppColors.deepBlue);
      expect(AppColors.goldenOrange, AppColors.warmOrange);
      expect(AppColors.mascotMint, AppColors.mintGreen);
      expect(AppColors.textPrimary, AppColors.primaryText);
      expect(AppColors.textSecondary, AppColors.bodyText);
      expect(AppColors.pageBackground, AppColors.iceBlue);
      expect(AppColors.contentCanvas, AppColors.cardBackground);
      expect(AppColors.border, AppColors.softBorder);
    });

    test('keeps semantic spacing aliases tied to the existing scale', () {
      expect(AppSpacing.section, AppSpacing.extraLarge);
      expect(AppSpacing.pagePadding, AppSpacing.large);
      expect(AppSpacing.extraSmall, lessThan(AppSpacing.small));
      expect(AppSpacing.small, lessThan(AppSpacing.medium));
      expect(AppSpacing.medium, lessThan(AppSpacing.large));
      expect(AppSpacing.large, lessThan(AppSpacing.extraLarge));
    });

    test('keeps every radius token positive and ordered by its role', () {
      final radii = [
        AppRadius.smallControl,
        AppRadius.input,
        AppRadius.button,
        AppRadius.popup,
        AppRadius.card,
        AppRadius.dialog,
        AppRadius.capsule,
      ];

      expect(radii.every((radius) => radius > 0), isTrue);
      for (var index = 1; index < radii.length; index++) {
        expect(radii[index - 1], lessThan(radii[index]));
      }
    });

    test('uses the approved stops and vertical direction for gradients', () {
      expect(AppGradients.authBackground.begin, Alignment.topLeft);
      expect(AppGradients.authBackground.end, Alignment.bottomRight);
      expect(AppGradients.authBackground.colors, [
        AppColors.authSky,
        AppColors.authCyan,
        AppColors.authBlue,
        AppColors.authDeepBlue,
      ]);
      expect(AppGradients.authFormSurface.colors, [
        AppColors.surface,
        AppColors.pageBackground,
      ]);
      expect(AppGradients.skyBackground.begin, Alignment.topCenter);
      expect(AppGradients.skyBackground.end, Alignment.bottomCenter);
      expect(AppGradients.skyBackground.colors, [
        AppColors.iceBlue,
        AppColors.softCyan,
        AppColors.cyanBlue,
      ]);
      expect(AppGradients.primaryAction.colors, [
        AppColors.royalBlue,
        AppColors.deepBlue,
      ]);
      expect(AppGradients.landscape.colors, [
        AppColors.lime,
        AppColors.grassGreen,
        AppColors.forestGreen,
      ]);
    });

    test('keeps palette roles distinct and opaque', () {
      final colors = [
        AppColors.brandPrimary,
        AppColors.actionBlue,
        AppColors.pageBackground,
        AppColors.contentCanvas,
        AppColors.warmSurface,
        AppColors.surface,
        AppColors.textPrimary,
        AppColors.textSecondary,
        AppColors.border,
        AppColors.activeNavigation,
        AppColors.successBackground,
        AppColors.warningBackground,
        AppColors.error,
        AppColors.stageBlue,
        AppColors.stageYellow,
        AppColors.stageMint,
        AppColors.stageCoral,
      ];

      expect(AppColors.brandPrimary, isNot(AppColors.actionBlue));
      expect(AppColors.pageBackground, isNot(AppColors.contentCanvas));
      expect(AppColors.contentCanvas, AppColors.surface);
      expect(AppColors.textPrimary, isNot(AppColors.textSecondary));
      expect(AppColors.stageBlue, isNot(AppColors.stageYellow));
      expect(colors.every((color) => color.a == 1.0), isTrue);
    });
  });

  group('application theme integration', () {
    test('maps semantic color roles into the color scheme and surfaces', () {
      expect(theme.colorScheme.primary, AppColors.brandPrimary);
      expect(theme.colorScheme.onPrimary, AppColors.surface);
      expect(theme.colorScheme.secondary, AppColors.actionBlue);
      expect(theme.colorScheme.onSecondary, AppColors.surface);
      expect(theme.colorScheme.error, AppColors.error);
      expect(theme.colorScheme.onError, AppColors.surface);
      expect(theme.colorScheme.surface, AppColors.surface);
      expect(theme.colorScheme.onSurface, AppColors.textPrimary);
      expect(theme.colorScheme.outline, AppColors.border);
      expect(theme.scaffoldBackgroundColor, AppColors.pageBackground);
      expect(theme.textTheme.bodyMedium?.color, AppColors.bodyText);
      expect(theme.textTheme.headlineLarge?.color, AppColors.secondaryHeading);
    });

    test('uses the configured type scale and platform font fallback', () {
      final textTheme = theme.textTheme;

      expect(
        textTheme.headlineLarge!.fontSize!,
        greaterThan(textTheme.headlineMedium!.fontSize!),
      );
      expect(
        textTheme.headlineMedium!.fontSize!,
        greaterThan(textTheme.titleLarge!.fontSize!),
      );
      expect(
        textTheme.titleLarge!.fontSize!,
        greaterThan(textTheme.titleMedium!.fontSize!),
      );
      expect(
        textTheme.bodyLarge!.fontSize!,
        greaterThan(textTheme.bodyMedium!.fontSize!),
      );
      expect(
        textTheme.labelLarge!.fontSize!,
        greaterThan(textTheme.labelMedium!.fontSize!),
      );
      expect(textTheme.headlineLarge?.fontWeight, FontWeight.w700);
      expect(textTheme.bodyMedium?.fontFamily, isNotEmpty);
      expect(AppTypography.textTheme.bodyMedium?.fontFamily, isNull);
    });

    test('integrates elevated and outlined button colors and shapes', () {
      final elevatedStyle = theme.elevatedButtonTheme.style!;
      final elevatedShape =
          elevatedStyle.shape!.resolve({})! as RoundedRectangleBorder;

      expect(elevatedStyle.backgroundColor!.resolve({}), AppColors.actionBlue);
      expect(elevatedStyle.foregroundColor!.resolve({}), AppColors.surface);
      expect(
        elevatedShape.borderRadius,
        BorderRadius.circular(AppRadius.button),
      );

      final outlinedStyle = theme.outlinedButtonTheme.style!;
      final outlinedShape =
          outlinedStyle.shape!.resolve({})! as RoundedRectangleBorder;

      expect(
        outlinedStyle.foregroundColor!.resolve({}),
        AppColors.brandPrimary,
      );
      expect(
        outlinedStyle.side!.resolve({}),
        const BorderSide(color: AppColors.border),
      );
      expect(
        outlinedShape.borderRadius,
        BorderRadius.circular(AppRadius.button),
      );
    });

    test('integrates input fill, border states, and radius', () {
      final inputTheme = theme.inputDecorationTheme;
      final enabledBorder = inputTheme.enabledBorder! as OutlineInputBorder;
      final focusedBorder = inputTheme.focusedBorder! as OutlineInputBorder;
      final errorBorder = inputTheme.errorBorder! as OutlineInputBorder;

      expect(inputTheme.filled, isTrue);
      expect(inputTheme.fillColor, AppColors.surface);
      expect(enabledBorder.borderSide.color, AppColors.border);
      expect(focusedBorder.borderSide.color, AppColors.brandPrimary);
      expect(focusedBorder.borderSide.width, 2);
      expect(errorBorder.borderSide.color, AppColors.error);
      expect(
        enabledBorder.borderRadius,
        BorderRadius.circular(AppRadius.input),
      );
      expect(focusedBorder.borderRadius, enabledBorder.borderRadius);
      expect(errorBorder.borderRadius, enabledBorder.borderRadius);
    });

    test('integrates card surface, border, and radius', () {
      final cardTheme = theme.cardTheme;
      final shape = cardTheme.shape! as RoundedRectangleBorder;

      expect(cardTheme.color, AppColors.surface);
      expect(cardTheme.elevation, 0);
      expect(shape.side.color, AppColors.border);
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.card));
    });

    test('integrates dialog surface and radius', () {
      final dialogTheme = theme.dialogTheme;
      final shape = dialogTheme.shape! as RoundedRectangleBorder;

      expect(dialogTheme.backgroundColor, AppColors.contentCanvas);
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.dialog));
    });

    test('integrates progress indicator colors', () {
      expect(theme.progressIndicatorTheme.color, AppColors.actionBlue);
      expect(theme.progressIndicatorTheme.linearTrackColor, AppColors.border);
    });
  });

  testWidgets('dialog text keeps theme colors and visual hierarchy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => const AlertDialog(
                  title: Text('Dialog title'),
                  content: Text('Dialog content'),
                ),
              ),
              child: const Text('Open dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();

    final titleStyle = DefaultTextStyle.of(
      tester.element(find.text('Dialog title')),
    ).style;
    final contentStyle = DefaultTextStyle.of(
      tester.element(find.text('Dialog content')),
    ).style;

    expect(titleStyle.color, AppColors.secondaryHeading);
    expect(contentStyle.color, AppColors.bodyText);
    expect(titleStyle.fontFamily, isNull);
    expect(contentStyle.fontFamily, isNull);
    expect(titleStyle.fontSize, greaterThan(contentStyle.fontSize!));
  });
}
