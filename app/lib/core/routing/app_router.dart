import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/presentation/about_screen.dart';
import '../../features/about/presentation/state_placeholder_screens.dart';
import '../../features/auth/data/auth_providers.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/checklist/presentation/checklist_screen.dart';
import '../../features/magma_status/presentation/beranda_screen.dart';
import '../../features/map/presentation/map_screen.dart';
import '../../features/points/presentation/add_point_screen.dart';
import '../../features/points/presentation/point_detail_screen.dart';
import '../../features/posko/presentation/posko_screen.dart';
import '../../features/validator/presentation/validator_screen.dart';
import 'app_routes.dart';
import 'app_shell.dart';

/// Membuat konfigurasi `GoRouter` untuk seluruh layar 01–13 dan layar Web.
GoRouter createAppRouter({
  String initialLocation = AppRoutes.beranda,
  bool Function()? isAuthenticated,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    redirect: (context, state) {
      if (state.matchedLocation == AppRoutes.pointNew &&
          isAuthenticated != null &&
          !isAuthenticated()) {
        return AppRoutes.auth;
      }
      return null;
    },
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.beranda,
                name: 'beranda',
                builder: (context, state) => const BerandaScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.map,
                name: 'map',
                builder: (context, state) => const MapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.checklist,
                name: 'checklist',
                builder: (context, state) => const ChecklistScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.posko,
                name: 'posko',
                builder: (context, state) => const PoskoScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.pointNew,
        name: 'point_new',
        builder: (context, state) => const AddPointScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.pointDetail,
        name: 'point_detail',
        builder: (context, state) => PointDetailScreen(
          pointId: state.pathParameters['id'] ?? 'pt-001',
          focusRoute: state.uri.queryParameters['focus'] == 'route',
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.auth,
        name: 'auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.validator,
        name: 'validator',
        builder: (context, state) => const ValidatorScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.about,
        name: 'about',
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.stateLoading,
        name: 'state_loading',
        builder: (context, state) => const LoadingStateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.stateEmpty,
        name: 'state_empty',
        builder: (context, state) => const EmptyStateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.stateError,
        name: 'state_error',
        builder: (context, state) => const ErrorStateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.stateOffline,
        name: 'state_offline',
        builder: (context, state) => const OfflineExpiredStateScreen(),
      ),
      // Alias eksplisit layar Web-01, Web-02, Web-03
      GoRoute(
        path: AppRoutes.webBeranda,
        redirect: (context, state) => AppRoutes.beranda,
      ),
      GoRoute(
        path: AppRoutes.webMap,
        redirect: (context, state) => AppRoutes.map,
      ),
      GoRoute(
        path: AppRoutes.webValidator,
        redirect: (context, state) => AppRoutes.validator,
      ),
    ],
    errorBuilder: (context, state) => const ErrorStateScreen(),
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = createAppRouter(
    isAuthenticated: () => ref.read(authSessionProvider).isAuthenticated,
  );
  ref.onDispose(router.dispose);
  return router;
});
