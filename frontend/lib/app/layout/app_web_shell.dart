import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_sidebar.dart';
import 'app_page_layout.dart';

class AppWebShell extends StatelessWidget {
  const AppWebShell.learner({
    super.key,
    required this.activeDestination,
    required this.onDestinationSelected,
    required this.header,
    required this.profileControl,
    required this.child,
  }) : _isLearner = true,
       _onLogout = null;

  const AppWebShell.admin({
    super.key,
    required this.activeDestination,
    required this.onDestinationSelected,
    required VoidCallback logoutCallback,
    required this.header,
    required this.profileControl,
    required this.child,
  }) : _isLearner = false,
       _onLogout = logoutCallback;

  final bool _isLearner;
  final AppSidebarDestination? activeDestination;
  final ValueChanged<AppSidebarDestination> onDestinationSelected;
  final VoidCallback? _onLogout;
  final Widget header;
  final Widget profileControl;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compactAdmin = !_isLearner && constraints.maxWidth < 760;
        final sidebar = _isLearner
            ? AppSidebar.learner(
                activeDestination: activeDestination,
                onDestinationSelected: onDestinationSelected,
              )
            : AppSidebar.admin(
                activeDestination: activeDestination,
                onDestinationSelected: onDestinationSelected,
                logoutCallback: _onLogout!,
                compact: compactAdmin,
              );

        return Scaffold(
          body: ColoredBox(
            color: AppColors.pageBackground,
            child: SizedBox.expand(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  sidebar,
                  if (!_isLearner)
                    Container(
                      key: const ValueKey('admin-binding-gutter'),
                      width: AppSpacing.medium,
                      decoration: const BoxDecoration(
                        gradient: AppGradients.authBackground,
                      ),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        _isLearner ? AppSpacing.small : 0,
                        AppSpacing.large,
                        AppSpacing.large,
                        AppSpacing.large,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _isLearner ? AppColors.contentCanvas : null,
                          gradient: _isLearner
                              ? null
                              : const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFFFFFFFF),
                                    Color(0xFFF5FAFF),
                                    Color(0xFFDCEEFF),
                                  ],
                                  stops: [0, 0.58, 1],
                                ),
                          borderRadius: BorderRadius.circular(AppRadius.dialog),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AppPageLayout(
                              header: header,
                              profileControl: profileControl,
                              isAdmin: !_isLearner,
                              child: child,
                            ),
                            if (_isLearner || !compactAdmin)
                              const Positioned(
                                left: -AppSpacing.medium,
                                top: AppSpacing.extraLarge,
                                bottom: AppSpacing.extraLarge,
                                child: _AppNotebookBinding(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AppNotebookBinding extends StatelessWidget {
  const _AppNotebookBinding();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final interval = AppSpacing.large * 3;
        final count = constraints.maxHeight > 0
            ? (constraints.maxHeight / interval).ceil()
            : 1;
        return SizedBox(
          width: AppSpacing.large,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              count,
              (_) => SizedBox(
                width: AppSpacing.extraLarge,
                height: AppSpacing.small,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: AppSpacing.small,
                        height: AppSpacing.small,
                        decoration: BoxDecoration(
                          color: AppColors.activeNavigation,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.border),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: AppSpacing.large,
                        height: AppSpacing.small,
                        decoration: BoxDecoration(
                          color: AppColors.actionBlue.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(
                            AppRadius.capsule,
                          ),
                        ),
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
  }
}
