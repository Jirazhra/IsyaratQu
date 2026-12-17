import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_help_overlay.dart';
import '../../shared/widgets/app_progress_indicator.dart';
import '../learning/learning_api.dart';

class LearnerHomePageHeader extends StatelessWidget {
  const LearnerHomePageHeader({super.key});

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
          'Beranda',
          style: textTheme.headlineLarge?.copyWith(
            color: AppColors.secondaryHeading,
            fontSize: 44,
          ),
        ),
        Text(
          'Yuk, lanjutkan petualangan belajarmu.',
          style: textTheme.titleMedium?.copyWith(color: AppColors.bodyText),
        ),
      ],
    );
  }
}

class LearnerHomePage extends StatefulWidget {
  const LearnerHomePage({
    super.key,
    required this.api,
    required this.displayName,
    required this.onLearn,
    required this.onResumeMaterial,
    this.onPractice,
    this.onQuizzes,
  });

  final LearningApi api;
  final String displayName;
  final VoidCallback onLearn;
  final ValueChanged<LearningRecentMaterial> onResumeMaterial;
  final VoidCallback? onPractice;
  final VoidCallback? onQuizzes;

  @override
  State<LearnerHomePage> createState() => _LearnerHomePageState();
}

class _LearnerHomePageState extends State<LearnerHomePage> {
  late Future<LearningProgressSummary> _progressFuture;
  bool _helpOpen = false;

  @override
  void initState() {
    super.initState();
    _progressFuture = widget.api.getLearningProgress();
  }

  void _retryProgress() {
    setState(() => _progressFuture = widget.api.getLearningProgress());
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WelcomeBanner(displayName: widget.displayName),
            const SizedBox(height: AppSpacing.large),
            _JourneyHeading(),
            const SizedBox(height: AppSpacing.medium),
            _LearningStages(onLearn: widget.onLearn),
            const SizedBox(height: AppSpacing.large),
            FutureBuilder<LearningProgressSummary>(
              future: _progressFuture,
              builder: (context, snapshot) {
                return _ActivityCards(
                  progress: snapshot.data,
                  isLoading: snapshot.connectionState != ConnectionState.done,
                  hasError: snapshot.hasError,
                  onRetry: _retryProgress,
                  onLearn: widget.onLearn,
                  onResumeMaterial: widget.onResumeMaterial,
                  onPractice: widget.onPractice,
                  onQuizzes: widget.onQuizzes,
                );
              },
            ),
            const SizedBox(height: AppSpacing.large),
            ExcludeSemantics(
              child: Image.asset(
                'assets/character/ikon/Aventura · buku di taman.png',
                height: 100,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
              ),
            ),
          ],
        ),
        if (_helpOpen)
          const Positioned.fill(child: ModalBarrier(color: Colors.transparent)),
        if (_helpOpen)
          Positioned(
            right: 0,
            bottom: 0,
            child: AppHelpOverlay.home(
              title: 'Petunjuk Belajar',
              message: 'Pilih satu tahap, lalu kembali kapan saja.',
              onClose: () => setState(() => _helpOpen = false),
            ),
          ),
        Positioned(
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: _helpOpen,
            child: Opacity(
              opacity: _helpOpen ? 0 : 1,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _helpOpen = true),
                icon: const Icon(Icons.help_outline),
                label: const Text('Bantuan'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    final name = displayName.trim().isEmpty ? 'Sahabat' : displayName.trim();
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        constraints: const BoxConstraints(minHeight: 210),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.mintGreen, AppColors.leafGreen],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _BannerRays())),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 34,
              child: CustomPaint(painter: _BannerHills()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.large,
                AppSpacing.large,
                AppSpacing.large,
                AppSpacing.extraLarge,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 700;
                  final copy = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Assalamu’alaikum, $name!',
                        style: textTheme.headlineMedium?.copyWith(
                          color: AppColors.darkNavy,
                          fontSize: compact ? 25 : 34,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.small),
                      Text(
                        'Ayo belajar Al-Qur’an Isyarat bersama Lumi dan Mimi',
                        style: textTheme.titleLarge?.copyWith(
                          color: AppColors.secondaryHeading,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.sunnyGold,
                          borderRadius: BorderRadius.circular(AppRadius.button),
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
                                const Icon(Icons.menu_book_outlined, size: 20),
                                const SizedBox(width: AppSpacing.small),
                                Text(
                                  'Metode Kitabah',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: AppColors.darkNavy,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        copy,
                        const SizedBox(height: AppSpacing.small),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Image.asset(
                            'assets/character/maskot/LuMihoree.png',
                            height: 118,
                            fit: BoxFit.contain,
                            semanticLabel:
                                'Lumi si kucing dan Mimi si kunang-kunang',
                          ),
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 7, child: copy),
                      Expanded(
                        flex: 3,
                        child: Image.asset(
                          'assets/character/maskot/LuMihoree.png',
                          height: 176,
                          fit: BoxFit.contain,
                          semanticLabel:
                              'Lumi si kucing dan Mimi si kunang-kunang',
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyHeading extends StatelessWidget {
  const _JourneyHeading();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.medium,
      runSpacing: AppSpacing.small,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.sunnyGold,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(color: AppColors.learningGoldBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.medium,
              vertical: AppSpacing.small,
            ),
            child: Text(
              'Perjalanan Belajar',
              style: textTheme.headlineMedium?.copyWith(
                color: AppColors.darkNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Text(
          'Urutan disarankan, tetapi kamu boleh memilih tahap mana saja.',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.secondaryHeading,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _LearningStages extends StatelessWidget {
  const _LearningStages({required this.onLearn});

  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1500
            ? 4
            : constraints.maxWidth >= 760
            ? 2
            : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _stages.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppSpacing.medium,
            mainAxisSpacing: AppSpacing.medium,
            childAspectRatio: columns == 4
                ? 1.45
                : columns == 2
                ? 1.65
                : constraints.maxWidth < 520
                ? 1.1
                : 2.1,
          ),
          itemBuilder: (context, index) =>
              _StageCard(stage: _stages[index], onPressed: onLearn),
        );
      },
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.stage, required this.onPressed});

  final _HomeStage stage;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: stage.gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: stage.border, width: 2),
        boxShadow: [
          BoxShadow(
            color: stage.border.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final badge = DecoratedBox(
              decoration: BoxDecoration(
                color: stage.badge,
                borderRadius: BorderRadius.circular(AppRadius.input),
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
            );
            final title = Text(
              stage.title,
              style: textTheme.titleLarge?.copyWith(
                color: AppColors.darkNavy,
                fontWeight: FontWeight.w700,
              ),
            );
            final description = Text(
              stage.description,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryHeading,
              ),
            );
            final artwork = ExcludeSemantics(
              child: Image.asset(
                stage.image,
                fit: BoxFit.contain,
                height: constraints.maxWidth < 480 ? 72 : 112,
              ),
            );
            if (constraints.maxWidth < 480) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      badge,
                      const Spacer(),
                      SizedBox(width: 72, height: 68, child: artwork),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.small),
                  title,
                  description,
                  const SizedBox(height: AppSpacing.small),
                  AppButton(
                    label: stage.action,
                    onPressed: onPressed,
                    minimumHeight: 42,
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      badge,
                      const SizedBox(height: AppSpacing.small),
                      title,
                      description,
                      const SizedBox(height: AppSpacing.small),
                      AppButton(
                        label: stage.action,
                        onPressed: onPressed,
                        minimumHeight: 42,
                        trailingIcon: Icons.arrow_forward,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.small),
                Expanded(flex: 4, child: artwork),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ActivityCards extends StatelessWidget {
  const _ActivityCards({
    required this.progress,
    required this.isLoading,
    required this.hasError,
    required this.onRetry,
    required this.onLearn,
    required this.onResumeMaterial,
    required this.onPractice,
    required this.onQuizzes,
  });

  final LearningProgressSummary? progress;
  final bool isLoading;
  final bool hasError;
  final VoidCallback onRetry;
  final VoidCallback onLearn;
  final ValueChanged<LearningRecentMaterial> onResumeMaterial;
  final VoidCallback? onPractice;
  final VoidCallback? onQuizzes;

  @override
  Widget build(BuildContext context) {
    final publishedRecent = progress?.recentMaterials
        .where((item) => item.publicationStatus == 'published')
        .toList(growable: false);
    final recent = publishedRecent == null || publishedRecent.isEmpty
        ? null
        : publishedRecent.first;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1500
            ? 3
            : constraints.maxWidth >= 850
            ? 2
            : 1;
        final cards = [
          _ActivityCard(
            title: 'Lanjutkan Belajar',
            description: hasError
                ? 'Progresmu belum dapat dimuat.'
                : isLoading
                ? 'Memuat materi terakhir…'
                : recent == null
                ? 'Belum mulai? Yuk, kenali huruf pertama.'
                : 'Materi terakhir: ${recent.title}',
            image: 'assets/character/ikon/lanjutkanbelajar.png',
            gradient: AppGradients.learningLetters,
            borderColor: AppColors.learningLettersBorder,
            buttonLabel: hasError
                ? 'Coba Lagi'
                : recent == null
                ? 'Mulai Belajar'
                : 'Lanjutkan Belajar',
            onPressed: hasError
                ? onRetry
                : recent == null
                ? onLearn
                : () => onResumeMaterial(recent),
            progress: progress,
            isLoading: isLoading,
          ),
          _ActivityCard(
            title: 'Latihan',
            description: 'Lihat contoh sesuai materi, lalu berlatih.',
            image: 'assets/character/ikon/latihanisyarat.png',
            gradient: AppGradients.learningHarakat,
            borderColor: AppColors.learningCoralBorder,
            buttonLabel: 'Pilih Materi',
            onPressed: onPractice,
          ),
          _ActivityCard(
            title: 'Kuis',
            description: 'Jawab soal dari kuis yang sudah diterbitkan.',
            image: 'assets/character/ikon/Stiker buku · aksen kuis.png',
            gradient: AppGradients.learningReading,
            borderColor: AppColors.learningVioletBorder,
            buttonLabel: 'Pilih Kuis',
            onPressed: onQuizzes,
          ),
        ];
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: AppSpacing.medium,
          mainAxisSpacing: AppSpacing.medium,
          childAspectRatio: columns == 3
              ? 1.72
              : columns == 2
              ? 1.45
              : constraints.maxWidth < 520
              ? 1.0
              : 2.4,
          children: cards,
        );
      },
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.title,
    required this.description,
    required this.image,
    required this.gradient,
    required this.borderColor,
    required this.buttonLabel,
    this.onPressed,
    this.progress,
    this.isLoading = false,
  });

  final String title;
  final String description;
  final String image;
  final Gradient gradient;
  final Color borderColor;
  final String buttonLabel;
  final VoidCallback? onPressed;
  final LearningProgressSummary? progress;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final total = progress?.totalMaterials ?? 0;
    final completed = progress?.completedMaterials ?? 0;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: textTheme.headlineMedium?.copyWith(
            color: AppColors.darkNavy,
            fontSize: 26,
          ),
        ),
        Text(
          description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyLarge?.copyWith(
            color: AppColors.secondaryHeading,
          ),
        ),
      ],
    );
    final progressDetails = progress != null && title == 'Lanjutkan Belajar'
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.small),
              if (total > 0)
                AppProgressIndicator(
                  value: (completed / total).clamp(0.0, 1.0),
                  label: 'Progres materi',
                  valueLabel: '$completed dari $total materi selesai',
                )
              else
                Text(
                  'Materi belum tersedia.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.bodyText,
                  ),
                ),
              if (total > 0)
                Text(
                  '$completed dari $total materi selesai',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.bodyText,
                  ),
                ),
            ],
          )
        : const SizedBox.shrink();
    final loadingIndicator = isLoading && title == 'Lanjutkan Belajar'
        ? const Padding(
            padding: EdgeInsets.only(top: AppSpacing.small),
            child: LinearProgressIndicator(),
          )
        : const SizedBox.shrink();
    final action = Padding(
      padding: const EdgeInsets.only(top: AppSpacing.small),
      child: AppButton(
        label: buttonLabel,
        onPressed: onPressed,
        minimumHeight: 44,
        trailingIcon: onPressed == null ? null : Icons.arrow_forward,
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: borderColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: borderColor.withValues(alpha: 0.16),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final illustration = ExcludeSemantics(
              child: Image.asset(image, fit: BoxFit.contain, height: 120),
            );
            if (constraints.maxWidth < 480) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      SizedBox(width: 72, height: 76, child: illustration),
                      const SizedBox(width: AppSpacing.small),
                      Expanded(child: header),
                    ],
                  ),
                  progressDetails,
                  loadingIndicator,
                  action,
                ],
              );
            }
            return Row(
              children: [
                Expanded(flex: 4, child: illustration),
                const SizedBox(width: AppSpacing.small),
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      header,
                      progressDetails,
                      loadingIndicator,
                      action,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HomeStage {
  const _HomeStage({
    required this.number,
    required this.title,
    required this.description,
    required this.action,
    required this.image,
    required this.gradient,
    required this.badge,
    required this.border,
  });

  final int number;
  final String title;
  final String description;
  final String action;
  final String image;
  final Gradient gradient;
  final Color badge;
  final Color border;
}

const _stages = [
  _HomeStage(
    number: 1,
    title: 'Kenali Huruf',
    description: 'Bentuk dan nama huruf',
    action: 'Mulai Belajar',
    image: 'assets/character/ikon/kenalihuruf.png',
    gradient: AppGradients.learningLetters,
    badge: AppColors.learningLettersBadge,
    border: AppColors.learningLettersBorder,
  ),
  _HomeStage(
    number: 2,
    title: 'Kenali Harakat',
    description: 'Tanda baca pada huruf',
    action: 'Lihat Tahap',
    image: 'assets/character/ikon/kenaliharakat.png',
    gradient: AppGradients.learningHarakat,
    badge: AppColors.learningCoralBadge,
    border: AppColors.learningCoralBorder,
  ),
  _HomeStage(
    number: 3,
    title: 'Gabungkan',
    description: 'Huruf dan harakat',
    action: 'Lihat Tahap',
    image: 'assets/character/ikon/gabungkan.png',
    gradient: AppGradients.learningCombined,
    badge: AppColors.learningGoldBadge,
    border: AppColors.learningGoldBorder,
  ),
  _HomeStage(
    number: 4,
    title: 'Baca Bertahap',
    description: 'Latihan sesuai materi',
    action: 'Lihat Tahap',
    image: 'assets/character/ikon/bacabertahap.png',
    gradient: AppGradients.learningReading,
    badge: AppColors.learningVioletBadge,
    border: AppColors.learningVioletBorder,
  ),
];

class _BannerRays extends CustomPainter {
  const _BannerRays();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.78, size.height * 0.2);
    final paint = Paint()..color = AppColors.white.withValues(alpha: 0.12);
    for (var index = 0; index < 9; index++) {
      final left = size.width * (0.31 + index * 0.085);
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(left, 0)
        ..lineTo(left + size.width * 0.045, 0)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BannerRays oldDelegate) => false;
}

class _BannerHills extends CustomPainter {
  const _BannerHills();

  @override
  void paint(Canvas canvas, Size size) {
    final rear = Paint()..color = AppColors.lime;
    final front = Paint()..color = AppColors.leafGreen;
    final rearPath = Path()
      ..moveTo(0, size.height * 0.55)
      ..quadraticBezierTo(
        size.width * 0.2,
        -size.height * 0.25,
        size.width * 0.39,
        size.height * 0.6,
      )
      ..quadraticBezierTo(
        size.width * 0.6,
        size.height * 1.15,
        size.width * 0.78,
        size.height * 0.52,
      )
      ..quadraticBezierTo(
        size.width * 0.9,
        size.height * 0.12,
        size.width,
        size.height * 0.52,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final frontPath = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.32,
        size.width * 0.52,
        size.height * 0.78,
      )
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 1.1,
        size.width,
        size.height * 0.68,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(rearPath, rear);
    canvas.drawPath(frontPath, front);
  }

  @override
  bool shouldRepaint(covariant _BannerHills oldDelegate) => false;
}
