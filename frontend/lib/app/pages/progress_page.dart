import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_progress_indicator.dart';
import '../learning/learning_api.dart';

class ProgressPageHeader extends StatelessWidget {
  const ProgressPageHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Buku petualanganku',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.brandPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(
          'Progres Belajarku',
          style: textTheme.headlineLarge?.copyWith(
            color: AppColors.secondaryHeading,
            fontSize: 44,
          ),
        ),
        Text(
          'Lihat perjalanan belajarmu, sedikit demi sedikit.',
          style: textTheme.titleMedium?.copyWith(color: AppColors.bodyText),
        ),
      ],
    );
  }
}

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key, required this.api, required this.onLearn});

  final LearningApi api;
  final VoidCallback onLearn;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  late Future<_ProgressData> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  Future<_ProgressData> _loadData() async {
    final results = await Future.wait<Object>([
      widget.api.getLearningProgress(),
      widget.api.getMaterialProgressList(),
      widget.api.getQuizAttempts(),
      widget.api.getPracticeSessions(),
      widget.api.getCategories(),
    ]);
    final summary = results[0] as LearningProgressSummary;
    final materialProgress = results[1] as List<LearningMaterialProgress>;
    final quizAttempts = results[2] as List<QuizAttemptSummary>;
    final practiceSessions = results[3] as List<PracticeSession>;
    final categories = results[4] as List<LearningCategory>;
    final categoryNames = {for (final item in categories) item.id: item.name};
    final materials = await Future.wait(
      materialProgress.map((item) async {
        LearningMaterialDetail? detail;
        if (item.publicationStatus == 'published') {
          try {
            detail = await widget.api.getMaterialDetail(item.materialId);
          } on Object {
            detail = null;
          }
        }
        final categoryName = detail == null
            ? null
            : categoryNames[detail.material.categoryId];
        final media = detail?.media
            .where((item) => item.mediaType == 'image')
            .toList(growable: false);
        return _MaterialProgressView(
          progress: item,
          categoryName: categoryName,
          media: media ?? const [],
        );
      }),
    );
    return _ProgressData(
      summary: summary,
      materials: materials,
      quizAttempts: quizAttempts,
      practiceSessions: practiceSessions,
    );
  }

  void _retry() {
    setState(() => _dataFuture = _loadData());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProgressData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.extraLarge),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return _ProgressError(onRetry: _retry);
        }
        final data = snapshot.requireData;
        return _ProgressContent(
          data: data,
          api: widget.api,
          onLearn: widget.onLearn,
        );
      },
    );
  }
}

class _ProgressData {
  const _ProgressData({
    required this.summary,
    required this.materials,
    required this.quizAttempts,
    required this.practiceSessions,
  });

  final LearningProgressSummary summary;
  final List<_MaterialProgressView> materials;
  final List<QuizAttemptSummary> quizAttempts;
  final List<PracticeSession> practiceSessions;
}

class _MaterialProgressView {
  const _MaterialProgressView({
    required this.progress,
    required this.categoryName,
    required this.media,
  });

  final LearningMaterialProgress progress;
  final String? categoryName;
  final List<LearningMedia> media;
}

class _ProgressContent extends StatelessWidget {
  const _ProgressContent({
    required this.data,
    required this.api,
    required this.onLearn,
  });

  final _ProgressData data;
  final LearningApi api;
  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    final summary = data.summary;
    final fraction = summary.totalMaterials == 0
        ? 0.0
        : (summary.completedMaterials / summary.totalMaterials).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary.totalMaterials == 0 &&
            summary.quizAttempts == 0 &&
            summary.practiceSessions == 0)
          const _NoProgressNotice(),
        LayoutBuilder(
          builder: (context, constraints) {
            final count = constraints.maxWidth < 760 ? 1 : 3;
            final cards = [
              _SummaryCard(
                title: 'Materi Selesai',
                value: '${summary.completedMaterials}',
                detail: 'dari ${summary.totalMaterials} materi',
                icon: Icons.menu_book_outlined,
                gradient: AppGradients.learningLetters,
              ),
              _SummaryCard(
                title: 'Kuis Dikerjakan',
                value: '${summary.quizAttempts}',
                detail: '${summary.completedQuizAttempts} selesai',
                icon: Icons.check_rounded,
                gradient: AppGradients.learningReading,
              ),
              _SummaryCard(
                title: 'Sesi Latihan',
                value: '${summary.practiceSessions}',
                detail: '${summary.completedPracticeSessions} selesai',
                icon: Icons.edit_note_outlined,
                gradient: AppGradients.learningHarakat,
              ),
            ];
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: count,
                crossAxisSpacing: AppSpacing.medium,
                mainAxisSpacing: AppSpacing.medium,
                mainAxisExtent: 160,
              ),
              itemBuilder: (context, index) => cards[index],
            );
          },
        ),
        const SizedBox(height: AppSpacing.large),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 940;
            final journey = _JourneyCard(
              data: data,
              progressValue: fraction,
              api: api,
            );
            final continueCard = _ContinueCard(
              materials: data.materials,
              onLearn: onLearn,
            );
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  journey,
                  const SizedBox(height: AppSpacing.large),
                  continueCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: journey),
                const SizedBox(width: AppSpacing.large),
                Expanded(flex: 4, child: continueCard),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.large),
        _HistoryCard(data: data),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.gradient,
  });

  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: AppColors.brandPrimary.withValues(alpha: .35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Row(
          children: [
            Icon(icon, size: 36, color: AppColors.brandPrimary),
            const SizedBox(width: AppSpacing.medium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppColors.primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  Text(detail, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyCard extends StatelessWidget {
  const _JourneyCard({
    required this.data,
    required this.progressValue,
    required this.api,
  });

  final _ProgressData data;
  final double progressValue;
  final LearningApi api;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<_MaterialProgressView>>{};
    for (final material in data.materials) {
      final category = material.categoryName ?? 'Kategori belum tersedia';
      grouped.putIfAbsent(category, () => []).add(material);
    }
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Perjalanan Belajarku',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Membuka materi belum dihitung selesai. ${data.summary.inProgressMaterials} materi sedang dipelajari.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.bodyText),
          ),
          const SizedBox(height: AppSpacing.medium),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Penyelesaian materi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text('${(progressValue * 100).round()}%'),
            ],
          ),
          const SizedBox(height: AppSpacing.small),
          AppProgressIndicator(
            value: progressValue,
            label: 'Penyelesaian materi',
            valueLabel: '${(progressValue * 100).round()} persen',
          ),
          const SizedBox(height: AppSpacing.large),
          if (grouped.isEmpty)
            const _InlineEmpty(
              message: 'Belum ada materi belajar yang tersedia.',
            ),
          for (final entry in grouped.entries) ...[
            _CategoryProgressGroup(
              title: entry.key,
              materials: entry.value,
              api: api,
            ),
            const SizedBox(height: AppSpacing.medium),
          ],
        ],
      ),
    );
  }
}

class _CategoryProgressGroup extends StatelessWidget {
  const _CategoryProgressGroup({
    required this.title,
    required this.materials,
    required this.api,
  });

  final String title;
  final List<_MaterialProgressView> materials;
  final LearningApi api;

  @override
  Widget build(BuildContext context) {
    final completed = materials
        .where((item) => item.progress.progressStatus == 'completed')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            Text('$completed dari ${materials.length} selesai'),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        for (final item in materials)
          _MaterialProgressRow(material: item, api: api),
      ],
    );
  }
}

class _MaterialProgressRow extends StatelessWidget {
  const _MaterialProgressRow({required this.material, required this.api});

  final _MaterialProgressView material;
  final LearningApi api;

  @override
  Widget build(BuildContext context) {
    final progress = material.progress;
    final media = material.media.isEmpty ? null : material.media.first;
    final status = switch (progress.progressStatus) {
      'completed' => 'Selesai dipelajari',
      'in_progress' => 'Sedang dipelajari',
      _ => 'Belum dimulai',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.small),
      child: Row(
        children: [
          if (media != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: Image.network(
                api.mediaUri(media).toString(),
                headers: api.mediaHeaders,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                semanticLabel: media.altText ?? 'Ilustrasi ${progress.title}',
                errorBuilder: (context, error, stackTrace) =>
                    const _MaterialThumb(),
              ),
            )
          else
            const _MaterialThumb(),
          const SizedBox(width: AppSpacing.medium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  progress.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(status, style: Theme.of(context).textTheme.bodySmall),
                if (progress.progressStatus == 'completed' &&
                    progress.completedAt != null)
                  Text(
                    'Selesai ${_formatDate(progress.completedAt!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (progress.publicationStatus != 'published')
                  Text(
                    'Materi tidak lagi diterbitkan',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.secondaryText),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialThumb extends StatelessWidget {
  const _MaterialThumb();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 52,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.lightCyan,
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.input)),
        ),
        child: Icon(Icons.menu_book_outlined, color: AppColors.brandPrimary),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.materials, required this.onLearn});

  final List<_MaterialProgressView> materials;
  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    final unfinished = materials
        .where(
          (item) =>
              item.progress.publicationStatus == 'published' &&
              item.progress.progressStatus != 'completed',
        )
        .take(3)
        .toList(growable: false);
    return AppCard.learningStage(
      stage: AppLearningStage.harakat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Yuk, lanjutkan',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Materi yang belum selesai',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.medium),
          if (unfinished.isEmpty)
            const _InlineEmpty(
              message: 'Belum ada materi yang perlu dilanjutkan.',
            ),
          for (final item in unfinished)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.small),
              child: Text(
                '• ${item.progress.title}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          const SizedBox(height: AppSpacing.small),
          AppButton(
            label: 'Belajar Lagi',
            onPressed: onLearn,
            trailingIcon: Icons.arrow_forward,
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.data});

  final _ProgressData data;

  @override
  Widget build(BuildContext context) {
    return AppCard.learningStage(
      stage: AppLearningStage.gradualReading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Riwayat Belajar',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.medium),
          Text('Kuis', style: Theme.of(context).textTheme.titleLarge),
          if (data.quizAttempts.isEmpty)
            const _InlineEmpty(message: 'Belum ada riwayat kuis.'),
          for (final attempt in data.quizAttempts)
            _HistoryRow(
              title:
                  '${attempt.quizTitle} · Percobaan ${attempt.attemptNumber}',
              date: attempt.completedAt ?? attempt.startedAt,
              result: attempt.status == 'completed'
                  ? '${attempt.correctAnswers} dari ${attempt.totalQuestions} benar'
                  : _attemptStatus(attempt.status),
            ),
          const SizedBox(height: AppSpacing.medium),
          Text('Latihan', style: Theme.of(context).textTheme.titleLarge),
          if (data.practiceSessions.isEmpty)
            const _InlineEmpty(message: 'Belum ada aktivitas latihan.'),
          for (final session in data.practiceSessions)
            _HistoryRow(
              title:
                  '${_practiceType(session.practiceType)} · ${session.title}',
              date: session.startedAt ?? 'Waktu tidak tersedia',
              result: session.assessmentStatus == 'not_assessed'
                  ? 'Belum dinilai${_durationLabel(session.durationSeconds)}'
                  : session.assessmentStatus,
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.title,
    required this.date,
    required this.result,
  });

  final String title;
  final String date;
  final String result;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.small),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.medium,
        vertical: AppSpacing.small,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dateAndResult = Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatDate(date),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(result),
            ],
          );
          if (constraints.maxWidth < 600) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                dateAndResult,
              ],
            );
          }
          return Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.medium),
              dateAndResult,
            ],
          );
        },
      ),
    );
  }
}

class _NoProgressNotice extends StatelessWidget {
  const _NoProgressNotice();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.large),
      child: AppCard(
        child: Row(
          children: [
            const Icon(
              Icons.auto_stories_outlined,
              color: AppColors.brandPrimary,
            ),
            const SizedBox(width: AppSpacing.medium),
            Expanded(
              child: Text(
                'Mulai dari Belajar. Perjalananmu akan muncul di sini setelah tercatat.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.small),
    child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
  );
}

class _ProgressError extends StatelessWidget {
  const _ProgressError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progres belum dapat dimuat.',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.small),
          const Text('Periksa koneksi, lalu coba lagi.'),
          const SizedBox(height: AppSpacing.medium),
          AppButton(label: 'Coba Lagi', onPressed: onRetry),
        ],
      ),
    );
  }
}

String _attemptStatus(String status) => switch (status) {
  'in_progress' => 'Belum selesai',
  'abandoned' => 'Ditinggalkan',
  _ => status,
};

String _practiceType(String? value) => switch (value) {
  'camera' => 'Latihan kamera',
  'guided' => 'Latihan terbimbing',
  _ => 'Latihan',
};

String _durationLabel(int? seconds) {
  if (seconds == null) return '';
  final minutes = seconds ~/ 60;
  final remainingSeconds = seconds % 60;
  if (minutes == 0) return ' · $remainingSeconds dtk';
  return ' · $minutes mnt';
}

String _formatDate(String value) {
  final date = DateTime.tryParse(value.replaceFirst(' ', 'T'));
  if (date == null) return value;
  final months = const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
