import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../learning/learning_api.dart';

class LearnerQuizListPage extends StatefulWidget {
  const LearnerQuizListPage({
    super.key,
    required this.api,
    required this.onStart,
    this.categoryId,
  });

  final LearningApi api;
  final ValueChanged<LearnerQuiz> onStart;
  final int? categoryId;

  @override
  State<LearnerQuizListPage> createState() => _LearnerQuizListPageState();
}

class _LearnerQuizListPageState extends State<LearnerQuizListPage> {
  late Future<List<LearnerQuiz>> _quizzes;

  @override
  void initState() {
    super.initState();
    _quizzes = widget.api.getQuizzes(categoryId: widget.categoryId);
  }

  void _retry() {
    setState(() {
      _quizzes = widget.api.getQuizzes(categoryId: widget.categoryId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Yuk, Main Kuis!',
          style: theme.headlineLarge?.copyWith(
            color: AppColors.secondaryHeading,
            fontSize: 42,
          ),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(
          'Pilih kuis dari materi yang sudah tersedia.',
          style: theme.titleMedium?.copyWith(color: AppColors.bodyText),
        ),
        const SizedBox(height: AppSpacing.large),
        FutureBuilder<List<LearnerQuiz>>(
          future: _quizzes,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.extraLarge),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return _QuizNotice(
                title: 'Kuis belum dapat dimuat.',
                message: _errorMessage(snapshot.error),
                actionLabel: 'Coba Lagi',
                onAction: _retry,
              );
            }
            final quizzes = snapshot.data ?? const <LearnerQuiz>[];
            if (quizzes.isEmpty) {
              return const _QuizNotice(
                title: 'Belum ada kuis yang diterbitkan.',
                message: 'Kuis akan muncul di sini setelah tersedia untuk dipelajari.',
              );
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900 ? 2 : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: quizzes.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: AppSpacing.medium,
                    mainAxisSpacing: AppSpacing.medium,
                    mainAxisExtent: 232,
                  ),
                  itemBuilder: (context, index) => _QuizCard(
                    quiz: quizzes[index],
                    onStart: () => widget.onStart(quizzes[index]),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class LearnerQuizAttemptPage extends StatefulWidget {
  const LearnerQuizAttemptPage({
    super.key,
    required this.api,
    required this.quizId,
    required this.onCompleted,
    required this.onExit,
  });

  final LearningApi api;
  final int quizId;
  final ValueChanged<int> onCompleted;
  final VoidCallback onExit;

  @override
  State<LearnerQuizAttemptPage> createState() => _LearnerQuizAttemptPageState();
}

class _LearnerQuizAttemptPageState extends State<LearnerQuizAttemptPage> {
  late Future<QuizAttemptContent> _attempt;
  QuizAttemptContent? _content;
  int _questionIndex = 0;
  int? _selectedOptionId;
  final Map<int, int> _selectedAnswers = {};
  bool _saving = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _attempt = widget.api.startQuizAttempt(widget.quizId);
  }

  void _retry() {
    setState(() {
      _content = null;
      _selectedAnswers.clear();
      _questionIndex = 0;
      _selectedOptionId = null;
      _attempt = widget.api.startQuizAttempt(widget.quizId);
    });
  }

  Future<void> _exitAttempt(QuizAttemptContent content) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari kuis?'),
        content: const Text(
          'Percobaan ini akan ditandai sebagai ditinggalkan. Kamu bisa mulai percobaan baru nanti.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjutkan Kuis'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      await widget.api.abandonQuizAttempt(content.attempt.id);
      if (mounted) widget.onExit();
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _actionError = _errorMessage(error);
        });
      }
    }
  }

  Future<void> _continue(QuizAttemptContent content) async {
    final question = content.questions[_questionIndex];
    final optionId = _selectedOptionId;
    if (optionId == null || _saving) return;
    final isLast = _questionIndex == content.questions.length - 1;
    if (isLast) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Selesaikan kuis?'),
          content: const Text(
            'Setelah dikirim, jawaban tidak dapat diubah. Nilai akan dihitung oleh server.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Periksa Lagi'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Kirim Jawaban'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      await widget.api.saveQuizAnswer(
        attemptId: content.attempt.id,
        questionId: question.id,
        selectedOptionId: optionId,
      );
      if (isLast) {
        await widget.api.submitQuizAttempt(content.attempt.id);
        if (mounted) {
          setState(() => _saving = false);
          widget.onCompleted(content.attempt.id);
        }
      } else if (mounted) {
        final nextIndex = _questionIndex + 1;
        setState(() {
          _questionIndex = nextIndex;
          _selectedOptionId = _selectedAnswers[content.questions[nextIndex].id];
          _saving = false;
        });
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _actionError = _errorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuizAttemptContent>(
      future: _attempt,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.extraLarge),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _QuizNotice(
            title: 'Kuis belum dapat dimulai.',
            message: _errorMessage(snapshot.error),
            actionLabel: 'Coba Lagi',
            onAction: _retry,
          );
        }
        final content = _content ??= snapshot.data!;
        if (_selectedAnswers.isEmpty) {
          for (final question in content.questions) {
            final selected = _selectedFor(question);
            if (selected != null) _selectedAnswers[question.id] = selected;
          }
        }
        if (content.questions.isEmpty) {
          return const _QuizNotice(
            title: 'Kuis ini belum memiliki soal.',
            message: 'Pilih kuis lain yang sudah memiliki soal terbit.',
          );
        }
        final question = content.questions[_questionIndex];
        _selectedOptionId ??= _selectedAnswers[question.id];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Soal ${_questionIndex + 1} dari ${content.questions.length}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.brandPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _saving ? null : () => _exitAttempt(content),
                  child: const Text('Keluar Kuis'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.small),
            LinearProgressIndicator(
              value: (_questionIndex + 1) / content.questions.length,
              minHeight: 8,
              borderRadius: BorderRadius.circular(AppRadius.capsule),
            ),
            const SizedBox(height: AppSpacing.large),
            Text(
              question.text,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: AppColors.secondaryHeading),
            ),
            if (question.media != null) ...[
              const SizedBox(height: AppSpacing.medium),
              _QuizMediaView(api: widget.api, media: question.media!),
            ],
            const SizedBox(height: AppSpacing.medium),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 3 : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: question.options.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: AppSpacing.small,
                    mainAxisSpacing: AppSpacing.small,
                    mainAxisExtent: columns == 1 ? 88 : 144,
                  ),
                  itemBuilder: (context, index) {
                    final option = question.options[index];
                    return _QuizOptionCard(
                      option: option,
                      letter: String.fromCharCode(65 + index),
                      selected: _selectedOptionId == option.id,
                      onTap: _saving
                          ? null
                          : () => setState(() {
                              _selectedOptionId = option.id;
                              _selectedAnswers[question.id] = option.id;
                              _actionError = null;
                            }),
                      api: widget.api,
                    );
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.medium),
            if (_actionError != null) ...[
              _InlineQuizError(message: _actionError!),
              const SizedBox(height: AppSpacing.small),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_questionIndex > 0)
                  SizedBox(
                    width: 220,
                    child: AppButton(
                      variant: AppButtonVariant.secondary,
                      label: 'Soal Sebelumnya',
                      isLoading: _saving,
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _questionIndex--;
                              _selectedOptionId =
                                  _selectedAnswers[content
                                      .questions[_questionIndex]
                                      .id];
                              _actionError = null;
                            }),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                SizedBox(
                  width: 240,
                  child: AppButton(
                    label: _questionIndex == content.questions.length - 1
                        ? 'Selesaikan Kuis'
                        : 'Soal Berikutnya',
                    trailingIcon: Icons.arrow_forward,
                    isLoading: _saving,
                    onPressed: _selectedOptionId == null
                        ? null
                        : () => _continue(content),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.section),
            Text(
              'Jawaban dan nilai mengikuti data soal yang diterbitkan.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.secondaryText),
            ),
          ],
        );
      },
    );
  }
}

class LearnerQuizResultPage extends StatefulWidget {
  const LearnerQuizResultPage({
    super.key,
    required this.api,
    required this.attemptId,
    required this.onRetry,
    required this.onProgress,
    required this.onLearn,
  });

  final LearningApi api;
  final int attemptId;
  final ValueChanged<int> onRetry;
  final VoidCallback onProgress;
  final VoidCallback onLearn;

  @override
  State<LearnerQuizResultPage> createState() => _LearnerQuizResultPageState();
}

class _LearnerQuizResultPageState extends State<LearnerQuizResultPage> {
  late Future<QuizAttemptContent> _result;

  @override
  void initState() {
    super.initState();
    _result = widget.api.getQuizAttemptDetail(widget.attemptId);
  }

  void _retryLoad() {
    setState(() {
      _result = widget.api.getQuizAttemptDetail(widget.attemptId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuizAttemptContent>(
      future: _result,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.extraLarge),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _QuizNotice(
            title: 'Hasil kuis belum dapat dimuat.',
            message: _errorMessage(snapshot.error),
            actionLabel: 'Coba Lagi',
            onAction: _retryLoad,
          );
        }
        final content = snapshot.data!;
        final attempt = content.attempt;
        if (attempt.status != 'completed') {
          return const _QuizNotice(
            title: 'Kuis belum selesai.',
            message: 'Hasil hanya tersedia setelah percobaan dikirim.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Kuis Selesai!',
              style: Theme.of(context).textTheme.headlineLarge
                  ?.copyWith(color: AppColors.secondaryHeading),
            ),
            const SizedBox(height: AppSpacing.extraSmall),
            Text(
              'Hasil percobaan ini tersimpan pada akunmu.',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: AppColors.bodyText),
            ),
            const SizedBox(height: AppSpacing.large),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.large),
              child: Wrap(
                spacing: AppSpacing.large,
                runSpacing: AppSpacing.medium,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  _ResultMetric(
                    label: 'Jawaban benar',
                    value:
                        '${attempt.correctAnswers} dari ${attempt.totalQuestions} soal',
                  ),
                  _ResultMetric(
                    label: 'Skor',
                    value: attempt.score == null
                        ? 'Belum tersedia'
                        : '${_scoreLabel(attempt.score!)}%',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.medium),
            for (var index = 0; index < content.questions.length; index++) ...[
              _ResultQuestionCard(
                index: index,
                question: content.questions[index],
                api: widget.api,
              ),
              const SizedBox(height: AppSpacing.small),
            ],
            const SizedBox(height: AppSpacing.medium),
            Wrap(
              spacing: AppSpacing.small,
              runSpacing: AppSpacing.small,
              children: [
                SizedBox(
                  width: 220,
                  child: AppButton(
                    label: 'Ulangi Kuis',
                    onPressed: () => widget.onRetry(attempt.quizId),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: AppButton(
                    variant: AppButtonVariant.secondary,
                    label: 'Lihat Progres',
                    onPressed: widget.onProgress,
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: AppButton(
                    variant: AppButtonVariant.secondary,
                    label: 'Kembali Belajar',
                    onPressed: widget.onLearn,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.quiz, required this.onStart});

  final LearnerQuiz quiz;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: AppGradients.learningReading,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Row(
                children: [
                  const Icon(Icons.quiz_outlined, color: AppColors.darkNavy),
                  const SizedBox(width: AppSpacing.small),
                  Expanded(
                    child: Text(
                      quiz.categoryName,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppColors.darkNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text('${quiz.questionCount} soal'),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            quiz.title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.secondaryHeading,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (quiz.description != null) ...[
            const SizedBox(height: AppSpacing.extraSmall),
            Text(
              quiz.description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const Spacer(),
          AppButton(
            label: 'Mulai Kuis',
            onPressed: quiz.questionCount == 0 ? null : onStart,
            trailingIcon: Icons.arrow_forward,
          ),
        ],
      ),
    );
  }
}

class _QuizOptionCard extends StatelessWidget {
  const _QuizOptionCard({
    required this.option,
    required this.letter,
    required this.selected,
    required this.onTap,
    required this.api,
  });

  final QuizOption option;
  final String letter;
  final bool selected;
  final VoidCallback? onTap;
  final LearningApi api;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Pilihan $letter${option.text == null ? '' : ': ${option.text}'}',
      child: Material(
        color: selected ? AppColors.learningLettersEnd : AppColors.iceBlue,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.small),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: selected ? AppColors.brandPrimary : AppColors.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: selected
                      ? AppColors.brandPrimary
                      : AppColors.skyBlue,
                  foregroundColor: selected
                      ? AppColors.white
                      : AppColors.darkNavy,
                  child: Text(letter),
                ),
                const SizedBox(width: AppSpacing.small),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (option.media != null)
                        SizedBox(
                          height: 64,
                          child: _QuizMediaView(api: api, media: option.media!),
                        ),
                      if (option.text != null)
                        Text(
                          option.text!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: AppColors.secondaryHeading),
                        ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.radio_button_checked,
                    color: AppColors.brandPrimary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuizMediaView extends StatelessWidget {
  const _QuizMediaView({required this.api, required this.media});

  final LearningApi api;
  final QuizMedia media;

  @override
  Widget build(BuildContext context) {
    final learningMedia = LearningMedia(
      id: media.id,
      filePath: media.filePath,
      mediaType: 'image',
      caption: media.caption,
      altText: media.altText,
    );
    return Image.network(
      api.mediaUri(learningMedia).toString(),
      headers: api.mediaHeaders,
      fit: BoxFit.contain,
      semanticLabel: media.altText ?? media.caption,
      errorBuilder: (context, error, stackTrace) => const Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: AppColors.secondaryText,
        ),
      ),
    );
  }
}

class _ResultQuestionCard extends StatelessWidget {
  const _ResultQuestionCard({
    required this.index,
    required this.question,
    required this.api,
  });

  final int index;
  final QuizQuestion question;
  final LearningApi api;

  @override
  Widget build(BuildContext context) {
    final isCorrect = question.isCorrect == true;
    final chosen = question.options.where((option) => option.isSelected);
    final selectedOption = chosen.isEmpty ? null : chosen.first;
    final correctOption = question.options.where(
      (option) => option.isCorrect == true,
    );
    final keyOption = correctOption.isEmpty ? null : correctOption.first;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Soal ${index + 1}: ${question.text}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.secondaryHeading,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (question.media != null) ...[
            const SizedBox(height: AppSpacing.small),
            SizedBox(
              height: 130,
              child: _QuizMediaView(api: api, media: question.media!),
            ),
          ],
          const SizedBox(height: AppSpacing.small),
          Text(
            selectedOption == null
                ? 'Belum dijawab'
                : 'Jawabanmu: ${selectedOption.text ?? 'Pilihan ${selectedOption.displayOrder}'}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          Text(
            keyOption == null
                ? 'Jawaban benar tidak disertakan oleh server.'
                : 'Jawaban benar: ${keyOption.text ?? 'Pilihan ${keyOption.displayOrder}'}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: isCorrect
                  ? AppColors.darkGreen
                  : AppColors.secondaryHeading,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (question.explanation != null) ...[
            const SizedBox(height: AppSpacing.extraSmall),
            Text(question.explanation!),
          ],
        ],
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppColors.secondaryHeading,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _QuizNotice extends StatelessWidget {
  const _QuizNotice({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.quiz_outlined,
          size: 42,
          color: AppColors.brandPrimary,
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: AppColors.secondaryHeading),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(message, textAlign: TextAlign.center),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: AppSpacing.medium),
          SizedBox(
            width: 220,
            child: AppButton(label: actionLabel!, onPressed: onAction),
          ),
        ],
      ],
    ),
  );
}

class _InlineQuizError extends StatelessWidget {
  const _InlineQuizError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppRadius.input),
      border: Border.all(color: AppColors.error),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.small),
      child: Text(message, style: const TextStyle(color: AppColors.error)),
    ),
  );
}

int? _selectedFor(QuizQuestion question) {
  if (question.selectedOptionId != null) return question.selectedOptionId;
  for (final option in question.options) {
    if (option.isSelected) return option.id;
  }
  return null;
}

String _errorMessage(Object? error) => error is LearningApiException
    ? error.message
    : 'Periksa koneksi lalu coba lagi.';

String _scoreLabel(double score) => score == score.roundToDouble()
    ? score.toStringAsFixed(0)
    : score.toStringAsFixed(2);
