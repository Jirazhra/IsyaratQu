import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../learning/learning_api.dart';

class PracticeMaterialSelectionPage extends StatefulWidget {
  const PracticeMaterialSelectionPage({
    super.key,
    required this.api,
    required this.onSelectMaterial,
    required this.onBack,
  });

  final LearningApi api;
  final ValueChanged<LearningMaterial> onSelectMaterial;
  final VoidCallback onBack;

  @override
  State<PracticeMaterialSelectionPage> createState() =>
      _PracticeMaterialSelectionPageState();
}

class _PracticeMaterialSelectionPageState
    extends State<PracticeMaterialSelectionPage> {
  late Future<List<_PracticeMaterialOption>> _materialsFuture;

  @override
  void initState() {
    super.initState();
    _materialsFuture = _loadMaterials();
  }

  Future<List<_PracticeMaterialOption>> _loadMaterials() async {
    final categories = await widget.api.getCategories();
    final materialsByCategory = await Future.wait(
      categories.map((category) => widget.api.getMaterials(category.id)),
    );
    final options = <_PracticeMaterialOption>[];
    for (var index = 0; index < categories.length; index++) {
      for (final material in materialsByCategory[index]) {
        options.add(
          _PracticeMaterialOption(
            category: categories[index],
            material: material,
          ),
        );
      }
    }
    options.sort((a, b) {
      final categoryOrder = a.category.displayOrder.compareTo(
        b.category.displayOrder,
      );
      if (categoryOrder != 0) return categoryOrder;
      final materialOrder = a.material.displayOrder.compareTo(
        b.material.displayOrder,
      );
      return materialOrder != 0
          ? materialOrder
          : a.material.id.compareTo(b.material.id);
    });
    return options;
  }

  void _retry() {
    setState(() {
      _materialsFuture = _loadMaterials();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_PracticeMaterialOption>>(
      future: _materialsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.large),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _SelectionNotice(
            icon: Icons.cloud_off_outlined,
            title: 'Materi latihan belum dapat dimuat.',
            message: snapshot.error is LearningApiException
                ? (snapshot.error! as LearningApiException).message
                : 'Periksa koneksi lalu coba lagi.',
            actionLabel: 'Coba Lagi',
            onAction: _retry,
            onBack: widget.onBack,
          );
        }

        final options = snapshot.data ?? const <_PracticeMaterialOption>[];
        if (options.isEmpty) {
          return _SelectionNotice(
            icon: Icons.menu_book_outlined,
            title: 'Belum ada materi latihan yang tersedia.',
            message:
                'Materi akan muncul di sini setelah tersedia untuk dipelajari.',
            actionLabel: 'Kembali ke Belajar',
            onAction: widget.onBack,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pilih materi latihan',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: AppColors.secondaryHeading),
            ),
            const SizedBox(height: AppSpacing.extraSmall),
            Text(
              'Pilih materi terbit untuk melihat contohnya dan mulai berlatih.',
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: AppColors.bodyText),
            ),
            const SizedBox(height: AppSpacing.medium),
            for (final option in options) ...[
              _PracticeMaterialCard(
                option: option,
                onSelect: () => widget.onSelectMaterial(option.material),
              ),
              const SizedBox(height: AppSpacing.small),
            ],
          ],
        );
      },
    );
  }
}

class _PracticeMaterialOption {
  const _PracticeMaterialOption({
    required this.category,
    required this.material,
  });

  final LearningCategory category;
  final LearningMaterial material;
}

class _PracticeMaterialCard extends StatelessWidget {
  const _PracticeMaterialCard({required this.option, required this.onSelect});

  final _PracticeMaterialOption option;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final material = option.material;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = constraints.maxWidth < 220
              ? constraints.maxWidth
              : 220.0;
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                option.category.name,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: AppColors.bodyText),
              ),
              const SizedBox(height: AppSpacing.extraSmall),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      material.title,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: AppColors.secondaryHeading),
                    ),
                  ),
                  if (material.arabicText?.isNotEmpty ?? false) ...[
                    const SizedBox(width: AppSpacing.small),
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        material.arabicText!,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(color: AppColors.secondaryHeading),
                      ),
                    ),
                  ],
                ],
              ),
              if (material.description?.isNotEmpty ?? false) ...[
                const SizedBox(height: AppSpacing.extraSmall),
                Text(
                  material.description!,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.bodyText),
                ),
              ],
            ],
          );

          if (constraints.maxWidth < 620) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                details,
                const SizedBox(height: AppSpacing.medium),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: buttonWidth,
                    child: _selectButton(context, material, onSelect),
                  ),
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: details),
              const SizedBox(width: AppSpacing.medium),
              SizedBox(
                width: buttonWidth,
                child: _selectButton(context, material, onSelect),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _selectButton(
    BuildContext context,
    LearningMaterial material,
    VoidCallback onSelect,
  ) => Semantics(
    button: true,
    label: 'Mulai latihan untuk ${material.title}',
    child: AppButton(
      label: 'Mulai Latihan',
      onPressed: onSelect,
      trailingIcon: Icons.arrow_forward,
    ),
  );
}

class _SelectionNotice extends StatelessWidget {
  const _SelectionNotice({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.onBack,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.sketchBlue),
          const SizedBox(height: AppSpacing.medium),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppColors.secondaryHeading),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.bodyText),
          ),
          const SizedBox(height: AppSpacing.medium),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.small,
            runSpacing: AppSpacing.small,
            children: [
              AppButton(label: actionLabel, onPressed: onAction),
              if (onBack != null)
                TextButton.icon(
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke Belajar'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
