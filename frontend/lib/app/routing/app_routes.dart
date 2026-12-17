import '../../shared/widgets/app_sidebar.dart';

enum AppRouteScope { public, learner, admin }

class AppRouteDefinition {
  const AppRouteDefinition({
    required this.location,
    required this.scope,
    this.destination,
  });

  final String location;
  final AppRouteScope scope;
  final AppSidebarDestination? destination;
}

abstract final class AppRoutes {
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';

  static const learnerHome = '/learner/home';
  static const learnerLearn = '/learner/learn';
  static const learnerLetters = '/learner/learn/letters';
  static const learnerPractice = '/learner/practice';
  static const learnerQuizzes = '/learner/quizzes';
  static const learnerQuizPlay = '/learner/quizzes/play';
  static const learnerQuizResult = '/learner/quizzes/result';
  static const learnerProgress = '/learner/progress';
  static const learnerProfile = '/learner/profile';

  static const adminDashboard = '/admin/dashboard';
  static const adminMaterials = '/admin/materials';
  static const adminQuizzes = '/admin/quizzes';
  static const adminUsers = '/admin/users';
  static const adminReports = '/admin/reports';

  static const definitions = <AppRouteDefinition>[
    AppRouteDefinition(location: welcome, scope: AppRouteScope.public),
    AppRouteDefinition(location: login, scope: AppRouteScope.public),
    AppRouteDefinition(location: register, scope: AppRouteScope.public),
    AppRouteDefinition(
      location: learnerHome,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.home,
    ),
    AppRouteDefinition(
      location: learnerLearn,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.learning,
    ),
    AppRouteDefinition(
      location: learnerLetters,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.learning,
    ),
    AppRouteDefinition(
      location: learnerPractice,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.practice,
    ),
    AppRouteDefinition(
      location: learnerQuizzes,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.practice,
    ),
    AppRouteDefinition(
      location: learnerQuizPlay,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.practice,
    ),
    AppRouteDefinition(
      location: learnerQuizResult,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.practice,
    ),
    AppRouteDefinition(
      location: learnerProgress,
      scope: AppRouteScope.learner,
      destination: AppSidebarDestination.progress,
    ),
    AppRouteDefinition(location: learnerProfile, scope: AppRouteScope.learner),
    AppRouteDefinition(
      location: adminDashboard,
      scope: AppRouteScope.admin,
      destination: AppSidebarDestination.adminDashboard,
    ),
    AppRouteDefinition(
      location: adminMaterials,
      scope: AppRouteScope.admin,
      destination: AppSidebarDestination.materials,
    ),
    AppRouteDefinition(
      location: adminQuizzes,
      scope: AppRouteScope.admin,
      destination: AppSidebarDestination.quizzes,
    ),
    AppRouteDefinition(
      location: adminUsers,
      scope: AppRouteScope.admin,
      destination: AppSidebarDestination.users,
    ),
    AppRouteDefinition(
      location: adminReports,
      scope: AppRouteScope.admin,
      destination: AppSidebarDestination.progressReports,
    ),
  ];

  static AppRouteDefinition? definitionFor(String location) {
    for (final definition in definitions) {
      if (definition.location == location) return definition;
    }
    return null;
  }
}

class AppNavigationEntry {
  const AppNavigationEntry({required this.destination, required this.location});

  final AppSidebarDestination destination;
  final String location;
}

abstract final class AppNavigationMetadata {
  static const learner = <AppNavigationEntry>[
    AppNavigationEntry(
      destination: AppSidebarDestination.home,
      location: AppRoutes.learnerHome,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.learning,
      location: AppRoutes.learnerLearn,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.practice,
      location: AppRoutes.learnerPractice,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.progress,
      location: AppRoutes.learnerProgress,
    ),
  ];

  static const admin = <AppNavigationEntry>[
    AppNavigationEntry(
      destination: AppSidebarDestination.adminDashboard,
      location: AppRoutes.adminDashboard,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.materials,
      location: AppRoutes.adminMaterials,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.quizzes,
      location: AppRoutes.adminQuizzes,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.users,
      location: AppRoutes.adminUsers,
    ),
    AppNavigationEntry(
      destination: AppSidebarDestination.progressReports,
      location: AppRoutes.adminReports,
    ),
  ];
}
