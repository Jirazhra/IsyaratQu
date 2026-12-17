import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

enum AppSidebarDestination {
  home('Beranda'),
  learning('Belajar'),
  practice('Latihan'),
  progress('Progres'),
  adminDashboard('Dashboard'),
  materials('Materi'),
  quizzes('Kuis'),
  users('Pengguna'),
  progressReports('Laporan Progres');

  const AppSidebarDestination(this.label);

  final String label;
}

class AppSidebar extends StatelessWidget {
  const AppSidebar.learner({
    super.key,
    required this.activeDestination,
    required this.onDestinationSelected,
  }) : _role = _SidebarRole.learner,
       onLogout = null,
       compact = false;

  const AppSidebar.admin({
    super.key,
    required this.activeDestination,
    required this.onDestinationSelected,
    required VoidCallback logoutCallback,
    this.compact = false,
  }) : _role = _SidebarRole.admin,
       onLogout = logoutCallback;

  final AppSidebarDestination? activeDestination;
  final ValueChanged<AppSidebarDestination> onDestinationSelected;
  final VoidCallback? onLogout;
  final bool compact;
  final _SidebarRole _role;

  bool get _isLearner => _role == _SidebarRole.learner;

  @override
  Widget build(BuildContext context) {
    final width = _isLearner
        ? 260.0
        : compact
        ? 76.0
        : 256.0;

    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: const BoxDecoration(color: AppColors.pageBackground),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Image(
                    image: AssetImage(
                      'assets/character/ikon/Aksen dekoratif · IsyaratQu.jpg',
                    ),
                    fit: BoxFit.cover,
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
            ),
            Positioned(
              left: -4,
              bottom: -4,
              width: 270,
              height: 245,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/character/ikon/Aventura · masjid dan taman.png',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomLeft,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.medium,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SidebarBrand(isLearner: _isLearner, compact: compact),
                    SizedBox(height: _isLearner ? 56 : 44),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            for (final item in _items)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.small,
                                ),
                                child: _SidebarEntry(
                                  destination: item.destination,
                                  icon: item.icon,
                                  active: item.destination == activeDestination,
                                  compact: compact,
                                  onTap: () =>
                                      onDestinationSelected(item.destination),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (!_isLearner) ...[
                      const Divider(color: AppColors.border),
                      _SidebarEntry(
                        destination: AppSidebarDestination.adminDashboard,
                        label: 'Keluar',
                        icon: Icons.logout,
                        active: false,
                        compact: compact,
                        onTap: onLogout,
                      ),
                      const SizedBox(height: AppSpacing.medium),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_SidebarItem> get _items => _isLearner
      ? const [
          _SidebarItem(
            AppSidebarDestination.home,
            'assets/character/ikon/home.png',
          ),
          _SidebarItem(
            AppSidebarDestination.learning,
            'assets/character/ikon/belajar.png',
          ),
          _SidebarItem(
            AppSidebarDestination.practice,
            'assets/character/ikon/latihan.png',
          ),
          _SidebarItem(
            AppSidebarDestination.progress,
            'assets/character/ikon/progres.png',
          ),
        ]
      : const [
          _SidebarItem(
            AppSidebarDestination.adminDashboard,
            Icons.dashboard_outlined,
          ),
          _SidebarItem(
            AppSidebarDestination.materials,
            Icons.menu_book_outlined,
          ),
          _SidebarItem(AppSidebarDestination.quizzes, Icons.quiz_outlined),
          _SidebarItem(AppSidebarDestination.users, Icons.people_outline),
          _SidebarItem(
            AppSidebarDestination.progressReports,
            Icons.bar_chart_outlined,
          ),
        ];
}

class _SidebarBrand extends StatelessWidget {
  const _SidebarBrand({required this.isLearner, this.compact = false});

  final bool isLearner;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.medium),
        child: Center(
          child: Tooltip(
            message: 'IsyaratQu Admin',
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.brandPrimary,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: const ImageIcon(
                AssetImage('assets/character/ikon/belajar.png'),
                color: AppColors.surface,
                size: 22,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.medium),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: const ImageIcon(
              AssetImage('assets/character/ikon/belajar.png'),
              color: AppColors.surface,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.small),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'IsyaratQu',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  isLearner ? 'Belajar Al-Qur’an lewat isyarat' : 'Admin',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarEntry extends StatelessWidget {
  const _SidebarEntry({
    required this.destination,
    required this.icon,
    required this.active,
    required this.onTap,
    this.label,
    this.compact = false,
  });

  final AppSidebarDestination destination;
  final Object icon;
  final bool active;
  final VoidCallback? onTap;
  final String? label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = active ? AppColors.surface : AppColors.textPrimary;

    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: label ?? destination.label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: active ? AppGradients.primaryAction : null,
          borderRadius: BorderRadius.circular(AppRadius.button),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppColors.brandPrimary.withValues(alpha: 0.24),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
            side: BorderSide(
              color: active ? AppColors.cyanBlue : Colors.transparent,
            ),
          ),
          child: Tooltip(
            message: compact ? label ?? destination.label : '',
            excludeFromSemantics: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.button),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.small,
                    vertical: AppSpacing.small,
                  ),
                  child: Row(
                    mainAxisAlignment: compact
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      IconTheme(
                        data: IconThemeData(color: foreground, size: 20),
                        child: icon is String
                            ? ImageIcon(AssetImage(icon as String))
                            : Icon(icon as IconData),
                      ),
                      if (!compact) ...[
                        const SizedBox(width: AppSpacing.small),
                        Expanded(
                          child: Text(
                            label ?? destination.label,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: foreground,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                          ),
                        ),
                        if (active)
                          const Icon(
                            Icons.chevron_right,
                            color: AppColors.surface,
                            size: 20,
                          ),
                      ],
                    ],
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

class _SidebarItem {
  const _SidebarItem(this.destination, this.icon);

  final AppSidebarDestination destination;
  final Object icon;
}

enum _SidebarRole { learner, admin }
