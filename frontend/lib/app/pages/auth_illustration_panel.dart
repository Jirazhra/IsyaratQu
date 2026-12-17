import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

class AuthIllustrationPanel extends StatelessWidget {
  const AuthIllustrationPanel({
    super.key,
    this.fitViewport = false,
    this.loginComposition = false,
    this.registrationComposition = false,
  });

  final bool fitViewport;
  final bool loginComposition;
  final bool registrationComposition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final topInset = loginComposition ? constraints.maxHeight * 0.15 : 0.0;
        final stackHeight = loginComposition
            ? (constraints.maxHeight - topInset - 80).clamp(0.0, 560.0)
            : fitViewport
            ? constraints.hasBoundedHeight
                  ? (constraints.maxHeight - 100).clamp(320.0, 560.0)
                  : 560.0
            : constraints.maxHeight > 600
            ? 560.0
            : 440.0;
        final scale = fitViewport || loginComposition ? stackHeight / 560 : 1.0;
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: Column(
            mainAxisSize: loginComposition ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kenalan dengan teman belajarmu yuk!',
                style:
                    (loginComposition || registrationComposition
                            ? theme.textTheme.headlineLarge
                            : theme.textTheme.headlineMedium)
                        ?.copyWith(
                          fontSize: loginComposition
                              ? (constraints.maxWidth < 760 ? 28 : 32)
                              : registrationComposition
                              ? (constraints.maxWidth < 760 ? 28 : 36)
                              : null,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                maxLines: loginComposition || registrationComposition
                    ? 1
                    : null,
                overflow: loginComposition || registrationComposition
                    ? TextOverflow.ellipsis
                    : null,
              ),
              const SizedBox(height: AppSpacing.large),
              SizedBox(
                height: stackHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height:
                          (loginComposition || registrationComposition
                              ? 420
                              : 360) *
                          scale,
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: Image.asset(
                            'assets/character/maskot/Dreamy Mosque Meadow Cutout.png',
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomLeft,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left:
                          constraints.maxWidth *
                          (loginComposition
                              ? 0.34
                              : registrationComposition
                              ? 0.36
                              : 0.28),
                      bottom:
                          (loginComposition
                              ? 42
                              : registrationComposition
                              ? 30
                              : 12) *
                          scale,
                      height:
                          (loginComposition
                              ? 280
                              : registrationComposition
                              ? 350
                              : 245) *
                          scale,
                      child: ExcludeSemantics(
                        child: Image.asset(
                          'assets/character/maskot/LumiHi.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    Positioned(
                      right:
                          constraints.maxWidth *
                          (loginComposition ? 0.17 : 0.08),
                      bottom:
                          (loginComposition
                              ? 220
                              : registrationComposition
                              ? 190
                              : 190) *
                          scale,
                      height:
                          (loginComposition
                              ? 138
                              : registrationComposition
                              ? 156
                              : 110) *
                          scale,
                      child: ExcludeSemantics(
                        child: Image.asset(
                          'assets/character/maskot/MimiHi.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    Positioned(
                      left: constraints.maxWidth * 0.12,
                      bottom:
                          (loginComposition
                              ? 330
                              : registrationComposition
                              ? 300
                              : 210) *
                          scale,
                      width:
                          constraints.maxWidth *
                          (loginComposition
                              ? 0.36
                              : registrationComposition
                              ? 0.38
                              : 0.43),
                      child: _MascotMessage(
                        text: 'Hai, aku Lumi, si kucing! Yuk, masuk dan belajar bersama kami!',
                        scale: scale * (registrationComposition ? 1.08 : 1),
                      ),
                    ),
                    Positioned(
                      right: constraints.maxWidth * 0.02,
                      bottom:
                          (loginComposition
                              ? 400
                              : registrationComposition
                              ? 360
                              : 295) *
                          scale,
                      width:
                          constraints.maxWidth *
                          (loginComposition
                              ? 0.36
                              : registrationComposition
                              ? 0.38
                              : 0.42),
                      child: _MascotMessage(
                        text: 'Assalamu’alaikum! Aku Mimi, si kunang-kunang. Siap menemanimu belajar!',
                        scale: scale * (registrationComposition ? 1.08 : 1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MascotMessage extends StatelessWidget {
  const _MascotMessage({required this.text, required this.scale});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: text,
      child: Container(
        padding: EdgeInsets.all(AppSpacing.medium * scale),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.successBackground),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: AppColors.textPrimary, fontSize: 16 * scale),
        ),
      ),
    );
  }
}
