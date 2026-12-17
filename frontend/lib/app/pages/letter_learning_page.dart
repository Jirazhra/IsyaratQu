import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../authenticated_video_preview.dart';
import '../learning/learning_api.dart';

class LetterLearningPageHeader extends StatelessWidget {
  const LetterLearningPageHeader({
    super.key,
    required this.onBack,
    this.categoryName,
  });

  final VoidCallback onBack;
  final String? categoryName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Belajar'),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.brandPrimary,
            padding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _categoryDisplayTitle(categoryName),
                    style: textTheme.headlineLarge?.copyWith(
                      color: AppColors.secondaryHeading,
                      fontSize: 44,
                    ),
                  ),
                  Text(
                    'Pilih huruf, lihat contoh isyaratnya, lalu coba perlahan.',
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.bodyText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.small),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.sunnyGold,
                borderRadius: BorderRadius.circular(AppRadius.capsule),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.darkGreen.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.medium,
                  vertical: AppSpacing.small,
                ),
                child: Text(
                  'Metode Kitabah',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.darkNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class LetterLearningPage extends StatefulWidget {
  const LetterLearningPage({
    super.key,
    required this.api,
    required this.categoryId,
    this.initialMaterialId,
    this.categoryName,
    required this.onStartPractice,
  });

  final LearningApi api;
  final int? categoryId;
  final int? initialMaterialId;
  final String? categoryName;
  final ValueChanged<LearningMaterial> onStartPractice;

  @override
  State<LetterLearningPage> createState() => _LetterLearningPageState();
}

class _LetterLearningPageState extends State<LetterLearningPage> {
  late Future<List<LearningMaterial>>? _materialsFuture;
  Future<_SelectedMaterialData>? _selectedFuture;
  int? _selectedId;
  bool _initialSelectionQueued = false;
  bool _showAllLetters = false;
  bool _helpOpen = false;
  bool _isCompleting = false;
  bool _isCompleted = false;
  String? _progressError;
  String? _completionError;

  String get _categoryTitle => _categoryDisplayTitle(widget.categoryName);

  @override
  void initState() {
    super.initState();
    final categoryId = widget.categoryId;
    _materialsFuture = categoryId == null
        ? null
        : widget.api.getMaterials(categoryId);
  }

  void _retryMaterials() {
    final categoryId = widget.categoryId;
    if (categoryId == null) return;
    setState(() {
      _initialSelectionQueued = false;
      _materialsFuture = widget.api.getMaterials(categoryId);
    });
  }

  void _queueInitialSelection(List<LearningMaterial> materials) {
    if (_initialSelectionQueued || materials.isEmpty) return;
    _initialSelectionQueued = true;
    final selected = materials.firstWhere(
      (material) => material.id == widget.initialMaterialId,
      orElse: () => materials.firstWhere(_isBa, orElse: () => materials.first),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _selectMaterial(selected);
    });
  }

  bool _isBa(LearningMaterial material) {
    return material.arabicText?.contains('ب') == true ||
        material.title.toLowerCase().contains('ba');
  }

  void _selectMaterial(LearningMaterial material) {
    if (_selectedId == material.id) return;
    setState(() {
      _selectedId = material.id;
      _selectedFuture = _loadSelectedMaterial(material.id);
      _isCompleted = false;
      _progressError = null;
      _completionError = null;
    });
    unawaited(_recordMaterialOpened(material.id));
  }

  Future<_SelectedMaterialData> _loadSelectedMaterial(int materialId) async {
    final results = await Future.wait<Object?>([
      widget.api.getMaterialDetail(materialId),
      widget.api.getMaterialProgress(materialId),
    ]);
    final detail = results[0]! as LearningMaterialDetail;
    final status = results[1] as String?;
    return _SelectedMaterialData(
      detail: detail,
      isCompleted: status == 'completed',
    );
  }

  Future<void> _recordMaterialOpened(int materialId) async {
    try {
      await widget.api.markMaterialOpened(materialId);
    } on Object catch (error) {
      if (!mounted || _selectedId != materialId) return;
      setState(() => _progressError = _messageFor(error));
    }
  }

  Future<void> _retryOpen(int materialId) async {
    setState(() => _progressError = null);
    await _recordMaterialOpened(materialId);
  }

  void _retrySelectedMaterial(int materialId) {
    setState(() {
      _selectedFuture = _loadSelectedMaterial(materialId);
      _completionError = null;
    });
    unawaited(_retryOpen(materialId));
  }

  Future<void> _markCompleted(LearningMaterial material) async {
    if (_isCompleting) return;
    setState(() {
      _isCompleting = true;
      _completionError = null;
    });
    try {
      await widget.api.markMaterialCompleted(material.id);
      if (!mounted || _selectedId != material.id) return;
      setState(() => _isCompleted = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Materi ditandai sudah dipelajari.')),
      );
    } on Object catch (error) {
      if (mounted && _selectedId == material.id) {
        setState(() => _completionError = _messageFor(error));
      }
    } finally {
      if (mounted) setState(() => _isCompleting = false);
    }
  }

  String _messageFor(Object error) {
    return error is LearningApiException
        ? error.message
        : 'Progres belum dapat disimpan. Coba lagi.';
  }

  @override
  Widget build(BuildContext context) {
    final materialsFuture = _materialsFuture;
    if (materialsFuture == null) {
      return _NoPublishedMaterials(
        message: 'Kategori $_categoryTitle belum tersedia.',
      );
    }
    return FutureBuilder<List<LearningMaterial>>(
      future: materialsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.extraLarge),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _LoadFailure(
            message: _categoryTitle == 'Kenali Huruf'
                ? 'Materi huruf belum dapat dimuat.'
                : 'Materi $_categoryTitle belum dapat dimuat.',
            onRetry: _retryMaterials,
          );
        }

        final materials = snapshot.data ?? const <LearningMaterial>[];
        _queueInitialSelection(materials);
        if (materials.isEmpty) {
          return const _NoPublishedMaterials();
        }

        return _buildLearningContent(materials);
      },
    );
  }

  Widget _buildLearningContent(List<LearningMaterial> materials) {
    final visibleMaterials = _showAllLetters || materials.length <= 12
        ? materials
        : materials.take(12).toList(growable: false);
    final selectedMaterial = materials.cast<LearningMaterial?>().firstWhere(
      (material) => material?.id == _selectedId,
      orElse: () => null,
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(
          ignoring: _helpOpen,
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 900) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _LetterPickerPanel(
                          materials: visibleMaterials,
                          allMaterialCount: materials.length,
                          selectedId: _selectedId,
                          showAll: _showAllLetters,
                          onSelect: _selectMaterial,
                          onToggleAll: () => setState(
                            () => _showAllLetters = !_showAllLetters,
                          ),
                          categoryTitle: _categoryTitle,
                        ),
                        const SizedBox(height: AppSpacing.medium),
                        _MaterialDetailPanel(
                          api: widget.api,
                          selectedFuture: _selectedFuture,
                          selectedId: _selectedId,
                          isCompleting: _isCompleting,
                          isCompleted: _isCompleted,
                          progressError: _progressError,
                          completionError: _completionError,
                          onRetryOpen: selectedMaterial == null
                              ? null
                              : () => _retryOpen(selectedMaterial.id),
                          onRetryDetail: selectedMaterial == null
                              ? null
                              : () =>
                                    _retrySelectedMaterial(selectedMaterial.id),
                          onComplete: selectedMaterial == null
                              ? null
                              : () => _markCompleted(selectedMaterial),
                          onStartPractice: () =>
                              widget.onStartPractice(selectedMaterial!),
                          categoryTitle: _categoryTitle,
                        ),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: _LetterPickerPanel(
                          materials: visibleMaterials,
                          allMaterialCount: materials.length,
                          selectedId: _selectedId,
                          showAll: _showAllLetters,
                          onSelect: _selectMaterial,
                          onToggleAll: () => setState(
                            () => _showAllLetters = !_showAllLetters,
                          ),
                          categoryTitle: _categoryTitle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.large),
                      Expanded(
                        flex: 7,
                        child: _MaterialDetailPanel(
                          api: widget.api,
                          selectedFuture: _selectedFuture,
                          selectedId: _selectedId,
                          isCompleting: _isCompleting,
                          isCompleted: _isCompleted,
                          progressError: _progressError,
                          completionError: _completionError,
                          onRetryOpen: selectedMaterial == null
                              ? null
                              : () => _retryOpen(selectedMaterial.id),
                          onRetryDetail: selectedMaterial == null
                              ? null
                              : () =>
                                    _retrySelectedMaterial(selectedMaterial.id),
                          onComplete: selectedMaterial == null
                              ? null
                              : () => _markCompleted(selectedMaterial),
                          onStartPractice: () =>
                              widget.onStartPractice(selectedMaterial!),
                          categoryTitle: _categoryTitle,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.medium),
              _LetterNavigation(
                materials: materials,
                selectedId: _selectedId,
                onSelect: _selectMaterial,
                onHelp: () => setState(() => _helpOpen = true),
              ),
            ],
          ),
        ),
        if (_helpOpen)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.transparent,
              child: Align(
                alignment: Alignment.bottomRight,
                child: _LearningHelpDialog(
                  onClose: () => setState(() => _helpOpen = false),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LetterPickerPanel extends StatelessWidget {
  const _LetterPickerPanel({
    required this.materials,
    required this.allMaterialCount,
    required this.selectedId,
    required this.showAll,
    required this.onSelect,
    required this.onToggleAll,
    required this.categoryTitle,
  });

  final List<LearningMaterial> materials;
  final int allMaterialCount;
  final int? selectedId;
  final bool showAll;
  final ValueChanged<LearningMaterial> onSelect;
  final VoidCallback onToggleAll;
  final String categoryTitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLetterCategory = categoryTitle == 'Kenali Huruf';
    final basicLetters = isLetterCategory
        ? materials.where((material) => material.displayOrder <= 28).toList()
        : materials;
    final additionalForms = isLetterCategory
        ? materials.where((material) => material.displayOrder > 28).toList()
        : const <LearningMaterial>[];

    Widget buildMaterialGrid(List<LearningMaterial> items) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final count = (constraints.maxWidth / 96).floor().clamp(2, 4);
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: count,
              crossAxisSpacing: AppSpacing.small,
              mainAxisSpacing: AppSpacing.small,
              childAspectRatio: 0.88,
            ),
            itemBuilder: (context, index) {
              final material = items[index];
              final isSelected = material.id == selectedId;
              final displayName = _materialDisplayName(material.title);
              return Semantics(
                button: true,
                selected: isSelected,
                label: '$displayName, ${material.arabicText ?? ''}',
                child: Material(
                  color: isSelected ? AppColors.iceBlue : AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    side: BorderSide(
                      color: isSelected
                          ? AppColors.brandPrimary
                          : AppColors.border,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: InkWell(
                    onTap: () => onSelect(material),
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.extraSmall),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                material.arabicText ?? material.title,
                                textDirection: TextDirection.rtl,
                                style: textTheme.headlineMedium?.copyWith(
                                  color: AppColors.secondaryHeading,
                                  fontSize: 34,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.extraSmall),
                              Text(
                                displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.bodyText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (isSelected)
                            const Positioned(
                              top: AppSpacing.extraSmall,
                              right: AppSpacing.extraSmall,
                              child: Icon(
                                Icons.check_circle,
                                color: AppColors.brandPrimary,
                                size: 20,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
    }

    Widget buildMaterialGroup(String title, List<LearningMaterial> items) {
      if (items.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.secondaryHeading,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          buildMaterialGrid(items),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppGradients.skyBackground,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.cyanBlue, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isLetterCategory ? 'Pilih Huruf' : 'Pilih Materi',
              style: textTheme.headlineMedium?.copyWith(
                color: AppColors.secondaryHeading,
                fontSize: 28,
              ),
            ),
            Text(
              isLetterCategory
                  ? 'Contoh huruf awal'
                  : 'Pilih materi yang tersedia di kategori ini.',
              style: textTheme.titleMedium?.copyWith(color: AppColors.bodyText),
            ),
            const SizedBox(height: AppSpacing.medium),
            if (isLetterCategory) ...[
              buildMaterialGroup('Huruf dasar', basicLetters),
              if (additionalForms.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.medium),
                buildMaterialGroup('Bentuk tambahan', additionalForms),
              ],
            ] else
              buildMaterialGrid(basicLetters),
            if (allMaterialCount > 12) ...[
              const SizedBox(height: AppSpacing.small),
              OutlinedButton.icon(
                onPressed: onToggleAll,
                icon: Icon(showAll ? Icons.expand_less : Icons.expand_more),
                label: Text(
                  showAll ? 'Tampilkan lebih sedikit' : 'Materi lainnya',
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.brandPrimary,
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.medium),
            Semantics(
              label: 'Centang menandai huruf yang dipilih.',
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: AppColors.brandPrimary),
                  const SizedBox(width: AppSpacing.small),
                  Expanded(
                    child: Text(
                      'Centang menandai huruf yang dipilih.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.bodyText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialDetailPanel extends StatelessWidget {
  const _MaterialDetailPanel({
    required this.api,
    required this.selectedFuture,
    required this.selectedId,
    required this.isCompleting,
    required this.isCompleted,
    required this.progressError,
    required this.completionError,
    required this.onRetryOpen,
    required this.onRetryDetail,
    required this.onComplete,
    required this.onStartPractice,
    required this.categoryTitle,
  });

  final LearningApi api;
  final Future<_SelectedMaterialData>? selectedFuture;
  final int? selectedId;
  final bool isCompleting;
  final bool isCompleted;
  final String? progressError;
  final String? completionError;
  final VoidCallback? onRetryOpen;
  final VoidCallback? onRetryDetail;
  final VoidCallback? onComplete;
  final VoidCallback onStartPractice;
  final String categoryTitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppGradients.authFormSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.cyanBlue, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: FutureBuilder<_SelectedMaterialData>(
          future: selectedFuture,
          builder: (context, snapshot) {
            if (selectedId == null ||
                snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 360,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return _LoadFailure(
                message: 'Detail materi belum dapat dimuat.',
                onRetry: onRetryDetail,
              );
            }

            final data = snapshot.data!;
            final material = data.detail.material;
            final completed = isCompleted || data.isCompleted;
            final media = data.detail.media
                .where(
                  (item) =>
                      item.mediaType == 'image' || item.mediaType == 'video',
                )
                .toList(growable: false);
            final image = _primaryImage(media);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        right: 116,
                        bottom: AppSpacing.small,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 108,
                            height: 88,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.sunnyGold,
                              borderRadius: BorderRadius.circular(
                                AppRadius.input,
                              ),
                            ),
                            child: material.arabicText == null
                                ? Text(
                                    'Tulisan Arab belum tersedia.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.secondaryHeading,
                                    ),
                                  )
                                : Text(
                                    material.arabicText!,
                                    textDirection: TextDirection.rtl,
                                    style: textTheme.headlineLarge?.copyWith(
                                      color: AppColors.secondaryHeading,
                                      fontSize: 52,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: AppSpacing.medium),
                          Expanded(
                            child: Text(
                              material.title,
                              style: textTheme.headlineMedium?.copyWith(
                                color: AppColors.secondaryHeading,
                                fontSize: 28,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: -8,
                      right: -4,
                      child: ExcludeSemantics(
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/character/maskot/LuMiapatuch.png',
                              width: 210,
                              height: 132,
                              fit: BoxFit.contain,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                _InstructionStep(
                  number: 1,
                  title: categoryTitle == 'Kenali Huruf'
                      ? 'Lihat Huruf'
                      : 'Lihat Materi',
                  text: material.description,
                  color: AppColors.iceBlue,
                ),
                _InstructionStep(
                  number: 2,
                  title: 'Lihat Isyarat',
                  text: null,
                  color: AppColors.iceBlue,
                ),
                const SizedBox(height: AppSpacing.small),
                _SignInstructionPanel(
                  api: api,
                  image: image,
                  media: media,
                  useSequence:
                      categoryTitle != 'Kenali Huruf' ||
                      media.length > 1 ||
                      media.any((item) => item.mediaType == 'video'),
                  isHarakat: categoryTitle == 'Kenali Harakat',
                  instruction: material.instruction,
                  references: data.detail.references,
                ),
                const SizedBox(height: AppSpacing.small),
                _InstructionStep(
                  number: 3,
                  title: 'Coba Tirukan',
                  text: 'Tirukan perlahan. Kamu boleh mengulang kapan saja.',
                  color: AppColors.mintGreen,
                ),
                if (progressError != null) ...[
                  _InlineError(message: progressError!, onRetry: onRetryOpen),
                ],
                const SizedBox(height: AppSpacing.medium),
                Wrap(
                  spacing: AppSpacing.small,
                  runSpacing: AppSpacing.small,
                  children: [
                    AppButton(
                      label: 'Latihan dengan Kamera',
                      onPressed: onStartPractice,
                      trailingIcon: Icons.videocam_outlined,
                      minimumHeight: 50,
                    ),
                    AppButton(
                      label: completed
                          ? 'Sudah Dipelajari'
                          : 'Tandai Sudah Dipelajari',
                      variant: AppButtonVariant.secondary,
                      onPressed: completed || isCompleting ? null : onComplete,
                      isLoading: isCompleting,
                      trailingIcon: Icons.check,
                      minimumHeight: 50,
                    ),
                  ],
                ),
                if (completionError != null)
                  _InlineError(message: completionError!, onRetry: onComplete),
              ],
            );
          },
        ),
      ),
    );
  }
}

LearningMedia? _primaryImage(List<LearningMedia> media) {
  final images = media.where((item) => item.mediaType == 'image').toList();
  if (images.isEmpty) return null;
  for (final image in images) {
    if (image.isPrimary) return image;
  }
  return images.first;
}

String _categoryDisplayTitle(String? name) {
  final normalized = name?.toLowerCase() ?? '';
  if (normalized.contains('huruf')) return 'Kenali Huruf';
  if (normalized.contains('harakat')) return 'Kenali Harakat';
  if (normalized.contains('gabung')) return 'Gabungkan';
  if (normalized.contains('bertahap') || normalized.contains('rangkaian')) {
    return 'Baca Bertahap';
  }
  return name?.trim().isNotEmpty == true ? name!.trim() : 'Kenali Huruf';
}

class _MaterialImage extends StatefulWidget {
  const _MaterialImage({required this.api, required this.media});

  final LearningApi api;
  final LearningMedia media;

  @override
  State<_MaterialImage> createState() => _MaterialImageState();
}

class _MaterialImageState extends State<_MaterialImage> {
  int _retryKey = 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 185, maxHeight: 280),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppGradients.skyBackground,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.cyanBlue),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: LayoutBuilder(
          builder: (context, constraints) => Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              boundaryMargin: const EdgeInsets.all(AppSpacing.medium),
              child: Container(
                width: math.min(constraints.maxWidth - 32, 260),
                height: math.min(constraints.maxHeight - 32, 260),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Image.network(
                  key: ValueKey(_retryKey),
                  widget.api.mediaUri(widget.media).toString(),
                  headers: widget.api.mediaHeaders,
                  fit: BoxFit.contain,
                  semanticLabel:
                      widget.media.altText ??
                      widget.media.caption ??
                      'Contoh isyarat',
                  errorBuilder: (context, error, stackTrace) =>
                      _MediaUnavailable(
                        onRetry: () => setState(() => _retryKey++),
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignInstructionPanel extends StatelessWidget {
  const _SignInstructionPanel({
    required this.api,
    required this.image,
    required this.media,
    required this.useSequence,
    required this.isHarakat,
    required this.instruction,
    required this.references,
  });

  final LearningApi api;
  final LearningMedia? image;
  final List<LearningMedia> media;
  final bool useSequence;
  final bool isHarakat;
  final String? instruction;
  final List<LearningReference> references;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return CustomPaint(
      foregroundPainter: _DashedRoundedBorderPainter(
        color: AppColors.illustrationBlue,
        radius: AppRadius.input,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.small),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final imagePanel = Container(
              constraints: const BoxConstraints(minHeight: 210),
              decoration: BoxDecoration(
                gradient: AppGradients.skyBackground,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              alignment: Alignment.center,
              child: media.isEmpty
                  ? const _MediaUnavailable()
                  : useSequence
                  ? _CategoryMediaSequence(
                      api: api,
                      media: media,
                      isHarakat: isHarakat,
                    )
                  : _MaterialImage(api: api, media: image ?? media.first),
            );
            final guidancePanel = Container(
              constraints: const BoxConstraints(minHeight: 210),
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: AppGradients.skyBackground,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              padding: const EdgeInsets.all(AppSpacing.medium),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    instruction?.trim().isNotEmpty == true
                        ? instruction!.trim()
                        : 'Petunjuk isyarat belum tersedia.',
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge?.copyWith(
                      color: AppColors.secondaryHeading,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    references.isEmpty
                        ? 'Sumber belum tersedia.'
                        : references.map(_referenceLabel).join('\n'),
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.bodyText,
                    ),
                  ),
                ],
              ),
            );

            if (!constraints.maxWidth.isFinite || constraints.maxWidth < 560) {
              return Column(
                children: [
                  imagePanel,
                  const SizedBox(height: AppSpacing.small),
                  guidancePanel,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 4, child: imagePanel),
                const SizedBox(width: AppSpacing.small),
                Expanded(flex: 7, child: guidancePanel),
              ],
            );
          },
        ),
      ),
    );
  }

  String _referenceLabel(LearningReference reference) {
    final details = <String>[
      if (reference.institution != null) reference.institution!,
      if (reference.publicationYear != null) '${reference.publicationYear}',
      if (reference.pageNumber != null) 'hlm. ${reference.pageNumber}',
    ];
    final suffix = details.isEmpty ? '' : ' (${details.join(', ')})';
    return '${reference.sourceTitle}$suffix';
  }
}

class _DashedRoundedBorderPainter extends CustomPainter {
  const _DashedRoundedBorderPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + 8, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 5;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRoundedBorderPainter oldDelegate) =>
      color != oldDelegate.color || radius != oldDelegate.radius;
}

class _MediaUnavailable extends StatelessWidget {
  const _MediaUnavailable({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 150),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.lightBackground,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Media isyarat belum tersedia.'),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
        ],
      ),
    );
  }
}

class _InstructionStep extends StatelessWidget {
  const _InstructionStep({
    required this.number,
    required this.title,
    required this.text,
    required this.color,
  });

  final int number;
  final String title;
  final String? text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.small),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color,
            foregroundColor: AppColors.brandPrimary,
            child: Text('$number', style: textTheme.titleMedium),
          ),
          const SizedBox(width: AppSpacing.small),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.secondaryHeading,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (text != null && text!.trim().isNotEmpty)
                  Text(
                    text!,
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.bodyText,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LetterNavigation extends StatelessWidget {
  const _LetterNavigation({
    required this.materials,
    required this.selectedId,
    required this.onSelect,
    required this.onHelp,
  });

  final List<LearningMaterial> materials;
  final int? selectedId;
  final ValueChanged<LearningMaterial> onSelect;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final currentIndex = materials.indexWhere((item) => item.id == selectedId);
    final previous = currentIndex > 0 ? materials[currentIndex - 1] : null;
    final next = currentIndex >= 0 && currentIndex < materials.length - 1
        ? materials[currentIndex + 1]
        : null;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runAlignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.small,
      runSpacing: AppSpacing.small,
      children: [
        AppButton(
          label: 'Huruf Sebelumnya',
          variant: AppButtonVariant.secondary,
          onPressed: previous == null ? null : () => onSelect(previous),
          trailingIcon: Icons.arrow_back,
        ),
        AppButton(
          label: 'Huruf Berikutnya',
          variant: AppButtonVariant.secondary,
          onPressed: next == null ? null : () => onSelect(next),
          trailingIcon: Icons.arrow_forward,
        ),
        OutlinedButton.icon(
          onPressed: onHelp,
          icon: const Icon(Icons.help_outline),
          label: const Text('Bantuan'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.secondaryHeading,
            backgroundColor: AppColors.cyanBlue,
            side: const BorderSide(color: AppColors.brandPrimary),
            minimumSize: const Size(140, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryMediaSequence extends StatelessWidget {
  const _CategoryMediaSequence({
    required this.api,
    required this.media,
    required this.isHarakat,
  });

  final LearningApi api;
  final List<LearningMedia> media;
  final bool isHarakat;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.small),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < media.length; index++) ...[
            if (index > 0) const SizedBox(height: AppSpacing.small),
            Row(
              key: ValueKey('learning-media-entry-${media[index].id}'),
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: AppColors.skyBlue,
                  foregroundColor: AppColors.darkNavy,
                  child: Text('${index + 1}'),
                ),
                const SizedBox(width: AppSpacing.small),
                Expanded(
                  child: SizedBox(
                    child: media[index].mediaType == 'image'
                        ? SizedBox(
                            height: 185,
                            child: _MaterialImage(
                              api: api,
                              media: media[index],
                            ),
                          )
                        : AuthenticatedVideoPreview(
                            key: ValueKey('learning-media-${media[index].id}'),
                            uri: api.mediaUri(media[index]),
                            headers: api.mediaHeaders,
                            resolveStreamUri: () =>
                                api.getAuthorizedMediaStreamUri(media[index]),
                          ),
                  ),
                ),
              ],
            ),
          ],
          if (media.length == 1 && media.single.mediaType == 'image') ...[
            const SizedBox(height: AppSpacing.small),
            Text(
              isHarakat
                  ? 'Urutan gambar gerakan belum tersedia.'
                  : 'Urutan media materi ini belum tersedia.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
            ),
          ],
        ],
      ),
    );
  }
}

class _LearningHelpDialog extends StatelessWidget {
  const _LearningHelpDialog({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width < 900 ? width - AppSpacing.large : 560.0;
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.helpOverlay,
          borderRadius: BorderRadius.circular(AppRadius.popup),
          border: Border.all(color: AppColors.cyanBlue, width: 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondaryHeading.withValues(alpha: 0.2),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Belajar Pelan-Pelan, Ya!',
                      style: textTheme.headlineMedium?.copyWith(
                        color: AppColors.secondaryHeading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup bantuan',
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                'Pilih huruf, lihat contoh isyaratnya, lalu coba tirukan. Minta bantuan pendamping kalau kamu bingung.',
                style: textTheme.bodyLarge?.copyWith(color: AppColors.bodyText),
              ),
              SizedBox(
                height: 150,
                child: ExcludeSemantics(
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned(
                        right: 20,
                        bottom: 0,
                        child: Image.asset(
                          'assets/character/maskot/LuMidiskusi.png',
                          width: 220,
                          height: 150,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AppButton(label: 'Oke, Mengerti', onPressed: onClose),
            ],
          ),
        ),
      ),
    );
  }
}

String _materialDisplayName(String title) {
  return title
      .replaceFirst(
        RegExp(
          r'^(?:mengenal\s+)?(?:huruf\s+hijaiyah|huruf)\s+',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.small),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          if (onRetry != null) ...[
            const SizedBox(height: AppSpacing.small),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoPublishedMaterials extends StatelessWidget {
  const _NoPublishedMaterials({
    this.message = 'Belum ada materi huruf yang diterbitkan.',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.extraLarge),
      child: Center(child: Text(message)),
    );
  }
}

class _SelectedMaterialData {
  const _SelectedMaterialData({
    required this.detail,
    required this.isCompleted,
  });

  final LearningMaterialDetail detail;
  final bool isCompleted;
}
