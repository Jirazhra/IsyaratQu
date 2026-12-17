import 'dart:async';

import 'package:flutter/material.dart';

import 'app/auth/auth_api.dart';
import 'app/auth/auth_api_client.dart';
import 'app/admin_dashboard_api.dart';
import 'app/admin_management_api.dart';
import 'app/auth/api_transport_stub.dart'
    if (dart.library.js_interop) 'app/auth/api_transport_web.dart'
    as browser_transport;
import 'app/pages/admin_management_pages.dart';
import 'app/layout/app_web_shell.dart';
import 'app/learning/learning_api.dart';
import 'app/pages/learning_page.dart';
import 'app/pages/admin_dashboard_page.dart';
import 'app/pages/learner_home_page.dart';
import 'app/pages/learner_quiz_pages.dart';
import 'app/pages/letter_learning_page.dart';
import 'app/pages/login_page.dart';
import 'app/pages/practice_material_selection_page.dart';
import 'app/pages/registration_page.dart';
import 'app/pages/practice_page.dart';
import 'app/pages/progress_page.dart';
import 'app/pages/learner_profile_page.dart';
import 'app/pages/welcome_page.dart';
import 'app/routing/app_routes.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_spacing.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/app_sidebar.dart';

void main() {
  final authApi = AuthApiClient();
  runApp(
    IsyaratQuApp(
      authApi: authApi,
      learningApi: LearningApiClient(accessToken: () => authApi.accessToken),
      adminDashboardApi: AdminDashboardApiClient(
        accessToken: () => authApi.accessToken,
      ),
      adminManagementApi: AdminManagementApiClient(
        accessToken: () => authApi.accessToken,
        transport: browser_transport.BrowserApiTransport(),
      ),
    ),
  );
}

class IsyaratQuApp extends StatelessWidget {
  const IsyaratQuApp({
    super.key,
    required this.authApi,
    this.learningApi,
    this.adminDashboardApi,
    this.adminManagementApi,
  });

  final AuthApi authApi;
  final LearningApi? learningApi;
  final AdminDashboardApi? adminDashboardApi;
  final AdminManagementApiClient? adminManagementApi;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IsyaratQu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.welcome,
      onGenerateRoute: _generateRoute,
    );
  }

  Route<void> _generateRoute(RouteSettings settings) {
    final location = settings.name ?? AppRoutes.welcome;
    final definition = AppRoutes.definitionFor(location);

    if (definition == null) return _welcomeRoute(settings);

    if (definition.scope == AppRouteScope.public) {
      switch (location) {
        case AppRoutes.welcome:
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => WelcomePage(
              onStart: () =>
                  Navigator.of(context).pushNamed(AppRoutes.register),
              onLogin: () => Navigator.of(context).pushNamed(AppRoutes.login),
            ),
          );
        case AppRoutes.login:
          final successMessage = settings.arguments is String
              ? settings.arguments! as String
              : null;
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => LoginPage(
              api: authApi,
              successMessage: successMessage,
              onBack: () => Navigator.of(context).maybePop(),
              onRegister: () =>
                  Navigator.of(context).pushNamed(AppRoutes.register),
              onAuthenticated: (session) {
                final destination = _destinationForRoles(session.user.roles);
                Navigator.of(context)
                    .pushNamedAndRemoveUntil(destination, (_) => false);
              },
            ),
          );
        case AppRoutes.register:
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => RegistrationPage(
              api: authApi,
              onLogin: () => Navigator.of(context).pushNamed(AppRoutes.login),
              onBack: () =>
                  Navigator.of(context)
                      .pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false),
              onRegistered: (receipt) => Navigator.of(context)
                  .pushReplacementNamed(
                    AppRoutes.login,
                    arguments: receipt.message,
                  ),
            ),
          );
      }
    }

    if (definition.scope == AppRouteScope.learner ||
        definition.scope == AppRouteScope.admin) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (context) => _AuthenticatedShellRoute(
          authApi: authApi,
          learningApi: learningApi,
          adminDashboardApi: adminDashboardApi,
          adminManagementApi: adminManagementApi,
          definition: definition,
          routeArguments: settings.arguments,
        ),
      );
    }

    return _welcomeRoute(settings);
  }

  Route<void> _welcomeRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (context) => WelcomePage(
        onStart: () => Navigator.of(context).pushNamed(AppRoutes.register),
        onLogin: () => Navigator.of(context).pushNamed(AppRoutes.login),
      ),
    );
  }

  String _destinationForRoles(List<String> roles) {
    if (roles.contains('admin')) return AppRoutes.adminDashboard;
    if (roles.contains('learner')) return AppRoutes.learnerHome;
    throw const AuthApiException('Akun belum memiliki hak akses.');
  }
}

class _AuthenticatedShellRoute extends StatelessWidget {
  const _AuthenticatedShellRoute({
    required this.authApi,
    required this.learningApi,
    required this.adminDashboardApi,
    required this.adminManagementApi,
    required this.definition,
    required this.routeArguments,
  });

  final AuthApi authApi;
  final LearningApi? learningApi;
  final AdminDashboardApi? adminDashboardApi;
  final AdminManagementApiClient? adminManagementApi;
  final AppRouteDefinition definition;
  final Object? routeArguments;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AuthUser>(
      future: authApi.currentUser(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: AppColors.pageBackground,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (snapshot.hasError || user == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Navigator.of(context)
                  .pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
            }
          });
          return const SizedBox.shrink();
        }

        final isAdmin = definition.scope == AppRouteScope.admin;
        final requiredRole = isAdmin ? 'admin' : 'learner';
        if (!user.roles.contains(requiredRole)) {
          final fallback = user.roles.contains('admin')
              ? AppRoutes.adminDashboard
              : user.roles.contains('learner')
              ? AppRoutes.learnerHome
              : AppRoutes.welcome;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Navigator.of(context).pushReplacementNamed(fallback);
            }
          });
          return const SizedBox.shrink();
        }

        return _AuthenticatedPageShell(
          authApi: authApi,
          learningApi: learningApi,
          adminDashboardApi: adminDashboardApi,
          adminManagementApi: adminManagementApi,
          user: user,
          isAdmin: isAdmin,
          activeDestination: definition.destination,
          routeLocation: definition.location,
          categoryId: _categoryIdFrom(routeArguments),
          categoryName: _categoryNameFrom(routeArguments),
          initialMaterialId: _initialMaterialIdFrom(routeArguments),
          practiceMaterialId: _practiceMaterialIdFrom(routeArguments),
          quizCategoryId: _quizCategoryIdFrom(routeArguments),
          quizId: _quizIdFrom(routeArguments),
          quizAttemptId: _quizAttemptIdFrom(routeArguments),
        );
      },
    );
  }
}

class _AuthenticatedPageShell extends StatelessWidget {
  const _AuthenticatedPageShell({
    required this.authApi,
    required this.learningApi,
    required this.adminDashboardApi,
    required this.adminManagementApi,
    required this.user,
    required this.isAdmin,
    required this.activeDestination,
    required this.routeLocation,
    required this.categoryId,
    required this.categoryName,
    required this.initialMaterialId,
    required this.practiceMaterialId,
    required this.quizCategoryId,
    required this.quizId,
    required this.quizAttemptId,
  });

  final AuthApi authApi;
  final LearningApi? learningApi;
  final AdminDashboardApi? adminDashboardApi;
  final AdminManagementApiClient? adminManagementApi;
  final AuthUser user;
  final bool isAdmin;
  final AppSidebarDestination? activeDestination;
  final String routeLocation;
  final int? categoryId;
  final String? categoryName;
  final int? initialMaterialId;
  final int? practiceMaterialId;
  final int? quizCategoryId;
  final int? quizId;
  final int? quizAttemptId;

  @override
  Widget build(BuildContext context) {
    void onDestinationSelected(AppSidebarDestination destination) {
      final entries = isAdmin
          ? AppNavigationMetadata.admin
          : AppNavigationMetadata.learner;
      for (final entry in entries) {
        if (entry.destination == destination) {
          Navigator.of(context).pushReplacementNamed(entry.location);
          break;
        }
      }
    }

    if (isAdmin) {
      final isDashboard = routeLocation == AppRoutes.adminDashboard;
      return AppWebShell.admin(
        activeDestination: activeDestination,
        onDestinationSelected: onDestinationSelected,
        logoutCallback: () => unawaited(_logout(context)),
        header: isDashboard
            ? const AdminDashboardPageHeader()
            : const SizedBox.shrink(),
        profileControl: _AccountIdentity(user: user),
        child: isDashboard
            ? adminDashboardApi == null
                  ? const _AdminServiceUnavailable()
                  : AdminDashboardPage(
                      api: adminDashboardApi!,
                      onManageMaterials: () =>
                          Navigator.of(context)
                              .pushReplacementNamed(AppRoutes.adminMaterials),
                      onManageQuizzes: () =>
                          Navigator.of(context)
                              .pushReplacementNamed(AppRoutes.adminQuizzes),
                      onViewReports: () =>
                          Navigator.of(context)
                              .pushReplacementNamed(AppRoutes.adminReports),
                    )
            : adminManagementApi == null
            ? const _AdminServiceUnavailable()
            : switch (routeLocation) {
                AppRoutes.adminMaterials => AdminMaterialsPage(
                  api: adminManagementApi!,
                ),
                AppRoutes.adminQuizzes => AdminQuizzesPage(
                  api: adminManagementApi!,
                ),
                AppRoutes.adminUsers => AdminUsersPage(
                  api: adminManagementApi!,
                ),
                AppRoutes.adminReports => AdminReportsPage(
                  api: adminManagementApi!,
                ),
                _ => const _AdminServiceUnavailable(),
              },
      );
    }

    return AppWebShell.learner(
      activeDestination: activeDestination,
      onDestinationSelected: onDestinationSelected,
      header: routeLocation == AppRoutes.learnerLearn
          ? const LearningPageHeader()
          : routeLocation == AppRoutes.learnerHome
          ? const LearnerHomePageHeader()
          : routeLocation == AppRoutes.learnerLetters
          ? LetterLearningPageHeader(
              categoryName: categoryName,
              onBack: () =>
                  Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.learnerLearn),
            )
          : routeLocation == AppRoutes.learnerPractice
          ? PracticePageHeader(
              onBack: () =>
                  Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.learnerLearn),
            )
          : routeLocation == AppRoutes.learnerProgress
          ? const ProgressPageHeader()
          : routeLocation == AppRoutes.learnerProfile
          ? LearnerProfilePageHeader(
              onBack: () =>
                  Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.learnerHome),
            )
          : const SizedBox.shrink(),
      profileControl: _AccountIdentity(
        user: user,
        onTap: routeLocation == AppRoutes.learnerProfile
            ? null
            : () => Navigator.of(
                context,
                rootNavigator: true,
              ).pushNamed(AppRoutes.learnerProfile),
      ),
      child: _learnerContent(context),
    );
  }

  Widget _learnerContent(BuildContext context) {
    final api = learningApi;
    if (routeLocation == AppRoutes.learnerHome) {
      if (api == null) {
        return const Text('Layanan belajar belum tersedia.');
      }
      return LearnerHomePage(
        api: api,
        displayName: user.displayName,
        onLearn: () =>
            Navigator.of(context).pushReplacementNamed(AppRoutes.learnerLearn),
        onResumeMaterial: (material) =>
            unawaited(_resumeMaterial(context, api, material)),
        onPractice: () =>
            Navigator.of(context).pushNamed(AppRoutes.learnerPractice),
        onQuizzes: () =>
            Navigator.of(context).pushNamed(AppRoutes.learnerQuizzes),
      );
    }
    if (routeLocation == AppRoutes.learnerLearn) {
      if (api == null) {
        return const Text('Layanan belajar belum tersedia.');
      }
      return LearningPage(
        api: api,
        onOpenLetters: (category) => Navigator.of(context).pushNamed(
          AppRoutes.learnerLetters,
          arguments: _LetterRouteArguments(
            categoryId: category?.id,
            categoryName: category?.name,
          ),
        ),
      );
    }
    if (routeLocation == AppRoutes.learnerLetters) {
      if (api == null) {
        return const Text('Layanan belajar belum tersedia.');
      }
      return LetterLearningPage(
        api: api,
        categoryId: categoryId,
        categoryName: categoryName,
        initialMaterialId: initialMaterialId,
        onStartPractice: (material) => Navigator.of(context).pushNamed(
          AppRoutes.learnerPractice,
          arguments: _PracticeRouteArguments(materialId: material.id),
        ),
      );
    }
    if (routeLocation == AppRoutes.learnerPractice) {
      if (api == null) {
        return const Text('Layanan belajar belum tersedia.');
      }
      if (practiceMaterialId == null) {
        return PracticeMaterialSelectionPage(
          api: api,
          onBack: () =>
              Navigator.of(context)
                  .pushReplacementNamed(AppRoutes.learnerLearn),
          onSelectMaterial: (material) =>
              Navigator.of(context).pushReplacementNamed(
                AppRoutes.learnerPractice,
                arguments: _PracticeRouteArguments(materialId: material.id),
              ),
        );
      }
      return PracticePage(
        api: api,
        materialId: practiceMaterialId,
        onBack: () =>
            Navigator.of(context).pushReplacementNamed(AppRoutes.learnerLearn),
      );
    }
    if (routeLocation == AppRoutes.learnerQuizzes) {
      if (api == null) {
        return const Text('Layanan kuis belum tersedia.');
      }
      return LearnerQuizListPage(
        api: api,
        categoryId: quizCategoryId,
        onStart: (quiz) =>
            Navigator.of(context)
                .pushNamed(AppRoutes.learnerQuizPlay, arguments: quiz.id),
      );
    }
    if (routeLocation == AppRoutes.learnerQuizPlay) {
      if (api == null || quizId == null) {
        return _RouteArgumentNotice(
          message: 'Pilih kuis terbit terlebih dahulu.',
          onBack: () =>
              Navigator.of(context)
                  .pushReplacementNamed(AppRoutes.learnerQuizzes),
        );
      }
      return LearnerQuizAttemptPage(
        api: api,
        quizId: quizId!,
        onCompleted: (attemptId) => Navigator.of(context).pushReplacementNamed(
          AppRoutes.learnerQuizResult,
          arguments: attemptId,
        ),
        onExit: () =>
            Navigator.of(context)
                .pushReplacementNamed(AppRoutes.learnerQuizzes),
      );
    }
    if (routeLocation == AppRoutes.learnerQuizResult) {
      if (api == null || quizAttemptId == null) {
        return _RouteArgumentNotice(
          message: 'Hasil kuis belum dapat dibuka tanpa ID percobaan.',
          onBack: () =>
              Navigator.of(context)
                  .pushReplacementNamed(AppRoutes.learnerQuizzes),
        );
      }
      return LearnerQuizResultPage(
        api: api,
        attemptId: quizAttemptId!,
        onRetry: (id) =>
            Navigator.of(context)
                .pushReplacementNamed(AppRoutes.learnerQuizPlay, arguments: id),
        onProgress: () =>
            Navigator.of(context)
                .pushReplacementNamed(AppRoutes.learnerProgress),
        onLearn: () =>
            Navigator.of(context).pushReplacementNamed(AppRoutes.learnerLearn),
      );
    }
    if (routeLocation == AppRoutes.learnerProgress) {
      if (api == null) {
        return const Text('Layanan progres belum tersedia.');
      }
      return ProgressPage(
        api: api,
        onLearn: () =>
            Navigator.of(context).pushReplacementNamed(AppRoutes.learnerLearn),
      );
    }
    if (routeLocation == AppRoutes.learnerProfile) {
      return LearnerProfilePage(
        user: user,
        learningApi: api,
        onBack: () =>
            Navigator.of(context).pushReplacementNamed(AppRoutes.learnerHome),
        onLogout: () => unawaited(_logout(context)),
      );
    }
    return const SizedBox.shrink();
  }

  Future<void> _resumeMaterial(
    BuildContext context,
    LearningApi api,
    LearningRecentMaterial material,
  ) async {
    try {
      final detail = await api.getMaterialDetail(material.materialId);
      if (!context.mounted) return;
      Navigator.of(context).pushNamed(
        AppRoutes.learnerLetters,
        arguments: _LetterRouteArguments(
          categoryId: detail.material.categoryId,
          initialMaterialId: material.materialId,
        ),
      );
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Materi terakhir belum dapat dibuka. Coba dari Belajar.',
          ),
        ),
      );
    }
  }

  Future<void> _logout(BuildContext context) async {
    try {
      await authApi.logout();
    } on Object {
      if (!context.mounted) return;
    }
    if (context.mounted) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
    }
  }
}

int? _categoryIdFrom(Object? arguments) {
  if (arguments is _LetterRouteArguments) return arguments.categoryId;
  if (arguments is int && arguments > 0) return arguments;
  return null;
}

String? _categoryNameFrom(Object? arguments) =>
    arguments is _LetterRouteArguments ? arguments.categoryName : null;

int? _initialMaterialIdFrom(Object? arguments) {
  if (arguments is _LetterRouteArguments) return arguments.initialMaterialId;
  return null;
}

int? _practiceMaterialIdFrom(Object? arguments) {
  if (arguments is _PracticeRouteArguments) return arguments.materialId;
  return null;
}

int? _quizCategoryIdFrom(Object? arguments) {
  if (arguments is int && arguments > 0) return arguments;
  return null;
}

int? _quizIdFrom(Object? arguments) {
  if (arguments is int && arguments > 0) return arguments;
  return null;
}

int? _quizAttemptIdFrom(Object? arguments) {
  if (arguments is int && arguments > 0) return arguments;
  return null;
}

class _RouteArgumentNotice extends StatelessWidget {
  const _RouteArgumentNotice({required this.message, required this.onBack});

  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.medium),
        TextButton.icon(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Kuis'),
        ),
      ],
    ),
  );
}

class _LetterRouteArguments {
  const _LetterRouteArguments({
    this.categoryId,
    this.initialMaterialId,
    this.categoryName,
  });

  final int? categoryId;
  final int? initialMaterialId;
  final String? categoryName;
}

class _PracticeRouteArguments {
  const _PracticeRouteArguments({required this.materialId});

  final int materialId;
}

class _AccountIdentity extends StatelessWidget {
  const _AccountIdentity({required this.user, this.onTap});

  final AuthUser user;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Akun ${user.displayName}',
      button: onTap != null,
      enabled: onTap != null,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            mouseCursor: onTap == null
                ? MouseCursor.defer
                : SystemMouseCursors.click,
            overlayColor: WidgetStatePropertyAll(
              AppColors.activeNavigation.withValues(alpha: 0.08),
            ),
            borderRadius: BorderRadius.circular(AppSpacing.large),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.small,
                vertical: AppSpacing.extraSmall,
              ),
              decoration: user.roles.contains('admin')
                  ? BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE0E9F2)),
                    )
                  : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    backgroundColor: user.roles.contains('admin')
                        ? const Color(0xFFDDEEFF)
                        : AppColors.activeNavigation,
                    child: Text(
                      user.displayName.isEmpty
                          ? '?'
                          : user.displayName.characters.first.toUpperCase(),
                      style: TextStyle(
                        color: user.roles.contains('admin')
                            ? const Color(0xFF17345F)
                            : AppColors.surface,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.small),
                  Flexible(
                    child: Text(
                      user.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminServiceUnavailable extends StatelessWidget {
  const _AdminServiceUnavailable();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Text('Layanan Admin belum tersedia.'),
    );
  }
}
