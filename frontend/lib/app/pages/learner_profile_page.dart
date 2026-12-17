import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_card.dart';
import '../auth/auth_api.dart';
import '../learning/learning_api.dart';

class LearnerProfilePageHeader extends StatelessWidget {
  const LearnerProfilePageHeader({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back),
        label: const Text('Kembali ke Beranda'),
      ),
    );
  }
}

class LearnerProfilePage extends StatelessWidget {
  const LearnerProfilePage({
    super.key,
    required this.user,
    required this.onBack,
    required this.onLogout,
    this.learningApi,
  });

  final AuthUser user;
  final VoidCallback onBack;
  final VoidCallback onLogout;
  final LearningApi? learningApi;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Profilku',
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(color: AppColors.secondaryHeading, fontSize: 44),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(
          'Informasi akun yang sedang digunakan.',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: AppColors.bodyText),
        ),
        const SizedBox(height: AppSpacing.large),
        LayoutBuilder(
          builder: (context, constraints) {
            final identity = _IdentityCard(user: user);
            final details = _AccountDetailsCard(user: user, api: learningApi);
            if (constraints.maxWidth < 760) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  const SizedBox(height: AppSpacing.medium),
                  details,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: identity),
                const SizedBox(width: AppSpacing.medium),
                Expanded(flex: 6, child: details),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.large),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 760) {
              return Column(
                children: [
                  _AboutCard(),
                  const SizedBox(height: AppSpacing.medium),
                  const _MascotCard(),
                ],
              );
            }
            return const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _AboutCard()),
                SizedBox(width: AppSpacing.medium),
                Expanded(flex: 3, child: _MascotCard()),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.large),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.home_outlined),
            label: const Text('Kembali ke Beranda'),
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar dari Akun'),
          ),
        ),
      ],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final initial = user.displayName.trim().isEmpty
        ? '?'
        : user.displayName.trim().characters.first.toUpperCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppGradients.learningLetters,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.cyanBlue),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 54,
              backgroundColor: AppColors.activeNavigation.withValues(
                alpha: .12,
              ),
              child: Text(
                initial,
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(color: AppColors.brandPrimary, fontSize: 48),
              ),
            ),
            const SizedBox(height: AppSpacing.medium),
            Text(
              user.displayName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: AppColors.secondaryHeading),
            ),
            const SizedBox(height: AppSpacing.extraSmall),
            Text(
              'Teman Belajar IsyaratQu',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: AppColors.bodyText),
            ),
            const SizedBox(height: AppSpacing.medium),
            Text(
              user.avatarPath == null || user.avatarPath!.isEmpty
                  ? 'Foto profil belum tersedia.'
                  : 'Foto profil belum dapat ditampilkan oleh layanan saat ini.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.bodyText),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountDetailsCard extends StatelessWidget {
  const _AccountDetailsCard({required this.user, required this.api});

  final AuthUser user;
  final LearningApi? api;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Akun',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: AppColors.secondaryHeading),
          ),
          const SizedBox(height: AppSpacing.medium),
          _ProfileField(label: 'Nama Tampilan', value: user.displayName),
          const SizedBox(height: AppSpacing.medium),
          _ProfileField(label: 'Nama Pengguna', value: user.username),
          const SizedBox(height: AppSpacing.medium),
          _ProfileField(
            label: 'Email',
            value: 'Belum tersedia pada layanan profil.',
          ),
          const SizedBox(height: AppSpacing.medium),
          _ProfileField(
            label: 'Peran',
            value: user.roles.map(_roleLabel).join(', '),
          ),
          const SizedBox(height: AppSpacing.medium),
          _LearningSummary(api: api),
        ],
      ),
    );
  }
}

class _LearningSummary extends StatelessWidget {
  const _LearningSummary({required this.api});

  final LearningApi? api;

  @override
  Widget build(BuildContext context) {
    final service = api;
    if (service == null) {
      return const _ProfileField(
        label: 'Progres Belajar',
        value: 'Ringkasan progres tidak tersedia.',
      );
    }
    return FutureBuilder<LearningProgressSummary>(
      future: service.getLearningProgress(),
      builder: (context, snapshot) {
        final progress = snapshot.data;
        final value = snapshot.connectionState != ConnectionState.done
            ? 'Memuat…'
            : snapshot.hasError || progress == null
            ? 'Belum dapat dimuat.'
            : '${progress.completedMaterials} dari ${progress.totalMaterials} materi selesai';
        return _ProfileField(label: 'Progres Belajar', value: value);
      },
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.extraSmall),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.medium,
            vertical: AppSpacing.medium,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: AppColors.border),
          ),
          child: SelectableText(
            value,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    return AppCard.learningStage(
      stage: AppLearningStage.letters,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tentang IsyaratQu',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Belajar Al-Qur’an melalui isyarat dengan materi Metode Kitabah. IsyaratQu mendampingi proses belajar bersama orang tua atau pengajar.',
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.bodyText),
          ),
        ],
      ),
    );
  }
}

class _MascotCard extends StatelessWidget {
  const _MascotCard();

  @override
  Widget build(BuildContext context) {
    return AppCard.learningStage(
      stage: AppLearningStage.combined,
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Image.asset(
              'assets/character/maskot/Lumihappy.png',
              height: 112,
              fit: BoxFit.contain,
              semanticLabel: 'Lumi si kucing',
            ),
          ),
          Flexible(
            child: Image.asset(
              'assets/character/maskot/Mimihappy.png',
              height: 96,
              fit: BoxFit.contain,
              semanticLabel: 'Mimi si kunang-kunang',
            ),
          ),
        ],
      ),
    );
  }
}

String _roleLabel(String role) => switch (role) {
  'learner' => 'Pelajar',
  'admin' => 'Admin',
  _ => role,
};
