import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../learning/learning_api.dart';

class LearningPageHeader extends StatelessWidget {
  const LearningPageHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.menu_book_outlined, color: AppColors.brandPrimary),
            const SizedBox(width: AppSpacing.small),
            Text(
              'Buku petualanganku',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.brandPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(
          'Belajar',
          style: textTheme.headlineLarge?.copyWith(
            color: AppColors.secondaryHeading,
            fontSize: 44,
          ),
        ),
        Text(
          'Pilih materi, lihat contohnya, lalu coba perlahan.',
          style: textTheme.titleMedium?.copyWith(color: AppColors.bodyText),
        ),
      ],
    );
  }
}

class LearningPage extends StatefulWidget {
  const LearningPage({
    super.key,
    required this.api,
    required this.onOpenLetters,
  });

  final LearningApi api;
  final ValueChanged<LearningCategory?> onOpenLetters;

  @override
  State<LearningPage> createState() => _LearningPageState();
}

class _LearningPageState extends State<LearningPage> {
  late Future<List<LearningCategory>> _categoriesFuture;
  bool _helpOpen = false;

  @override
  void initState() {
    super.initState();
    _categoriesFuture = widget.api.getCategories();
  }

  void _retryCategories() {
    setState(() => _categoriesFuture = widget.api.getCategories());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LearningJourneyBanner(
          helpOpen: _helpOpen,
          onHelp: () => setState(() => _helpOpen = true),
          onHelpClose: () => setState(() => _helpOpen = false),
        ),
        const SizedBox(height: AppSpacing.large),
        FutureBuilder<List<LearningCategory>>(
          future: _categoriesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.medium),
                child: LinearProgressIndicator(),
              );
            }
            final categoryLoadFailed = snapshot.hasError;
            final categories = snapshot.data ?? const <LearningCategory>[];
            final firstStageCategory = _categoryForStage(
              categories,
              _learningStages.first,
            );
            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 900 ? 1 : 2;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (categoryLoadFailed)
                      _CategoryLoadError(onRetry: _retryCategories)
                    else if (firstStageCategory == null)
                      const _CategoryUnavailableNotice(),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _learningStages.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: AppSpacing.large,
                        mainAxisSpacing: AppSpacing.large,
                        childAspectRatio: columns == 2
                            ? 1.95
                            : constraints.maxWidth < 520
                            ? 1.2
                            : 2.2,
                      ),
                      itemBuilder: (context, index) {
                        final stage = _learningStages[index];
                        final category = _categoryForStage(categories, stage);
                        return _LearningStageCard(
                          stage: stage,
                          onPressed: index == 0 || category != null
                              ? () => widget.onOpenLetters(category)
                              : null,
                        );
                      },
                    ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _CategoryUnavailableNotice extends StatelessWidget {
  const _CategoryUnavailableNotice();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.lightBackground,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppColors.brandPrimary),
              const SizedBox(width: AppSpacing.small),
              Expanded(
                child: Text(
                  'Kategori Kenali Huruf belum tersedia. Detail tetap bisa dibuka.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.bodyText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LearningJourneyBanner extends StatelessWidget {
  const _LearningJourneyBanner({
    required this.helpOpen,
    required this.onHelp,
    required this.onHelpClose,
  });

  final bool helpOpen;
  final VoidCallback onHelp;
  final VoidCallback onHelpClose;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 164),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.mintGreen,
                      AppColors.leafGreen,
                      AppColors.cyanBlue,
                    ],
                  ),
                ),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 44,
              child: CustomPaint(painter: _JourneyHillsPainter()),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.large),
              child: _JourneyBannerContent(helpOpen: helpOpen, onHelp: onHelp),
            ),
            if (helpOpen)
              Positioned.fill(child: _JourneyHelpPanel(onClose: onHelpClose)),
          ],
        ),
      ),
    );
  }
}

class _JourneyBannerContent extends StatelessWidget {
  const _JourneyBannerContent({required this.helpOpen, required this.onHelp});

  final bool helpOpen;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final badge = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.sunnyGold,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: AppSpacing.small,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.note_alt_outlined, size: 20),
              const SizedBox(width: AppSpacing.small),
              Text(
                'Perjalanan Belajar',
                style: textTheme.titleLarge?.copyWith(
                  color: AppColors.darkNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final description = Text(
      'Mulai dari tahap pertama, atau pilih materi yang ingin kamu ulang.',
      style: textTheme.bodyLarge?.copyWith(
        color: AppColors.secondaryHeading,
        fontWeight: FontWeight.w600,
      ),
    );
    final mascot = Image.asset(
      'assets/character/maskot/LuMihoree.png',
      height: 152,
      fit: BoxFit.contain,
      semanticLabel: 'Lumi si kucing dan Mimi si kunang-kunang',
    );
    final helpButton = AppButton(
      label: 'Bantuan',
      variant: AppButtonVariant.secondary,
      trailingIcon: Icons.help_outline,
      onPressed: helpOpen ? null : onHelp,
      minimumHeight: 54,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              badge,
              const SizedBox(height: AppSpacing.small),
              description,
              const SizedBox(height: AppSpacing.small),
              Row(
                children: [
                  Expanded(child: Align(child: mascot)),
                  const SizedBox(width: AppSpacing.small),
                  SizedBox(width: 184, child: helpButton),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  badge,
                  const SizedBox(height: AppSpacing.small),
                  description,
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.medium),
            Expanded(
              flex: 3,
              child: Align(alignment: Alignment.bottomCenter, child: mascot),
            ),
            const SizedBox(width: AppSpacing.medium),
            Expanded(flex: 2, child: helpButton),
          ],
        );
      },
    );
  }
}

class _JourneyHelpPanel extends StatelessWidget {
  const _JourneyHelpPanel({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.small),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.popup),
          border: Border.all(color: AppColors.cyanBlue, width: 2),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.large,
                AppSpacing.medium,
                72,
                AppSpacing.medium,
              ),
              child: Row(
                children: [
                  Image.asset(
                    'assets/character/maskot/Mimihappy.png',
                    width: 92,
                    height: 100,
                    fit: BoxFit.contain,
                    semanticLabel: 'Mimi si kunang-kunang',
                  ),
                  const SizedBox(width: AppSpacing.medium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Bingung mulai dari mana?',
                          style: textTheme.titleLarge?.copyWith(
                            color: AppColors.secondaryHeading,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.extraSmall),
                        Text(
                          'Mulai dari Kenali Huruf, ya. Lihat contoh isyaratnya, lalu coba pelan-pelan!',
                          style: textTheme.bodyLarge?.copyWith(
                            color: AppColors.bodyText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.small),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AppButton(
                            label: 'Oke, Mengerti',
                            onPressed: onClose,
                            trailingIcon: Icons.arrow_forward,
                          ),
                        ),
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
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryLoadError extends StatelessWidget {
  const _CategoryLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.large),
      child: Column(
        children: [
          const Text('Kategori belajar belum dapat dimuat.'),
          const SizedBox(height: AppSpacing.small),
          AppButton(
            label: 'Coba Lagi',
            variant: AppButtonVariant.secondary,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class _LearningStageCard extends StatelessWidget {
  const _LearningStageCard({required this.stage, required this.onPressed});

  final _LearningStage stage;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: stage.gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: stage.borderColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: stage.borderColor.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card - 2),
        child: Stack(
          children: [
            Positioned(
              right: AppSpacing.medium,
              top: AppSpacing.small,
              child: Icon(
                Icons.auto_awesome,
                color: AppColors.white.withValues(alpha: 0.96),
                size: 28,
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Icon(
                Icons.cloud,
                color: AppColors.white.withValues(alpha: 0.55),
                size: 42,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: stage.badgeColor,
                            borderRadius: BorderRadius.circular(
                              AppRadius.input,
                            ),
                            border: Border.all(color: stage.borderColor),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.small,
                              vertical: AppSpacing.extraSmall,
                            ),
                            child: Text(
                              'Tahap ${stage.number}',
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.darkNavy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.small),
                        Text(
                          stage.title,
                          style: textTheme.headlineMedium?.copyWith(
                            color: AppColors.secondaryHeading,
                            fontSize: 30,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.extraSmall),
                        Expanded(
                          child: Text(
                            stage.description,
                            style: textTheme.bodyLarge?.copyWith(
                              color: AppColors.secondaryHeading,
                            ),
                          ),
                        ),
                        AppButton(
                          label: stage.actionLabel,
                          onPressed: onPressed,
                          trailingIcon: Icons.arrow_forward,
                          minimumHeight: 48,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.small),
                  Expanded(flex: 4, child: _StageArtwork(stage: stage)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageArtwork extends StatelessWidget {
  const _StageArtwork({required this.stage});

  final _LearningStage stage;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 220, maxHeight: 180),
        decoration: BoxDecoration(
          color: AppColors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.white, width: 2),
        ),
        child: Center(
          child: Text(
            stage.artwork,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.brandPrimary,
              fontSize: stage.artwork.length > 5 ? 27 : 40,
              fontWeight: FontWeight.w600,
              height: 1.6,
            ),
          ),
        ),
      ),
    );
  }
}

class _JourneyHillsPainter extends CustomPainter {
  const _JourneyHillsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final backHill = Paint()..color = AppColors.lime;
    final frontHill = Paint()..color = AppColors.leafGreen;
    final backPath = Path()
      ..moveTo(0, size.height * 0.66)
      ..quadraticBezierTo(
        size.width * 0.2,
        size.height * 0.1,
        size.width * 0.38,
        size.height * 0.66,
      )
      ..quadraticBezierTo(
        size.width * 0.58,
        size.height * 1.08,
        size.width * 0.76,
        size.height * 0.55,
      )
      ..quadraticBezierTo(
        size.width * 0.91,
        size.height * 0.15,
        size.width,
        size.height * 0.58,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final frontPath = Path()
      ..moveTo(0, size.height * 0.83)
      ..quadraticBezierTo(
        size.width * 0.24,
        size.height * 0.38,
        size.width * 0.48,
        size.height * 0.82,
      )
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 1.13,
        size.width,
        size.height * 0.72,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(backPath, backHill);
    canvas.drawPath(frontPath, frontHill);
  }

  @override
  bool shouldRepaint(covariant _JourneyHillsPainter oldDelegate) => false;
}

class _LearningStage {
  const _LearningStage({
    required this.number,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.keywords,
    required this.artwork,
    required this.gradient,
    required this.badgeColor,
    required this.borderColor,
  });

  final int number;
  final String title;
  final String description;
  final String actionLabel;
  final List<String> keywords;
  final String artwork;
  final Gradient gradient;
  final Color badgeColor;
  final Color borderColor;
}

const _learningStages = [
  _LearningStage(
    number: 1,
    title: 'Kenali Huruf',
    description: 'Pelajari bentuk huruf hijaiyah dan contoh isyaratnya.',
    actionLabel: 'Lihat Huruf',
    keywords: ['huruf'],
    artwork: 'ا   ب   ت',
    gradient: AppGradients.learningLetters,
    badgeColor: AppColors.learningLettersBadge,
    borderColor: AppColors.learningLettersBorder,
  ),
  _LearningStage(
    number: 2,
    title: 'Kenali Harakat',
    description: 'Kenali tanda baca dan gerakan isyaratnya.',
    actionLabel: 'Lihat Harakat',
    keywords: ['harakat'],
    artwork: 'بَ   بُ   بِ',
    gradient: AppGradients.learningHarakat,
    badgeColor: AppColors.learningCoralBadge,
    borderColor: AppColors.learningCoralBorder,
  ),
  _LearningStage(
    number: 3,
    title: 'Gabungkan',
    description: 'Belajar menggabungkan huruf dengan harakat.',
    actionLabel: 'Mulai Belajar',
    keywords: ['gabung'],
    artwork: 'ب  +  َ  =  بَ',
    gradient: AppGradients.learningCombined,
    badgeColor: AppColors.learningGoldBadge,
    borderColor: AppColors.learningGoldBorder,
  ),
  _LearningStage(
    number: 4,
    title: 'Baca Bertahap',
    description: 'Coba rangkaian huruf dari materi yang dipelajari.',
    actionLabel: 'Lihat Materi',
    keywords: ['bertahap', 'rangkaian'],
    artwork: 'ا   ب   ت',
    gradient: AppGradients.learningReading,
    badgeColor: AppColors.learningVioletBadge,
    borderColor: AppColors.learningVioletBorder,
  ),
];

LearningCategory? _categoryForStage(
  List<LearningCategory> categories,
  _LearningStage stage,
) {
  final sorted = [...categories]
    ..sort((a, b) {
      final order = a.displayOrder.compareTo(b.displayOrder);
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
  for (final category in sorted) {
    final searchable = '${category.name} ${category.slug}'.toLowerCase();
    if (stage.keywords.any(searchable.contains)) return category;
  }
  final orderedMatches = sorted
      .where((category) => category.displayOrder == stage.number)
      .toList(growable: false);
  return orderedMatches.length == 1 ? orderedMatches.single : null;
}
