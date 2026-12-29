import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/storage/token_storage.dart';
import '../features/auth/presentation/views/login_screen.dart';
import '../features/auth/presentation/views/profile_screen.dart';
import '../features/courses/presentation/views/course_details_screen.dart';
import '../features/courses/presentation/views/my_courses_screen.dart';
import '../features/downloads/presentation/views/downloaded_videos_screen.dart';
import '../features/home/presentation/views/app_shell.dart';
import '../features/home/presentation/views/home_screen.dart';
import '../features/player/presentation/views/video_player_screen.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.login,
    redirect: (context, state) async {
      final token = await ref.read(tokenStorageProvider).read();
      final onLogin = state.matchedLocation == AppRoutes.login;

      if (token == null) return onLogin ? null : AppRoutes.login;
      return onLogin ? AppRoutes.home : null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [

          StatefulShellBranch(
            routes: [

              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.courses,
                builder: (context, state) => const MyCoursesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            
            routes: [
              GoRoute(
                path: AppRoutes.downloads,
                builder: (context, state) => const DownloadedVideosScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.course(':courseId'),
        builder: (context, state) =>
            CourseDetailsScreen(courseId: state.pathParameters['courseId']!),
      ),
      GoRoute(
        path: AppRoutes.lesson(':courseId', ':lessonId'),
        builder: (context, state) => VideoPlayerScreen(
          courseId: state.pathParameters['courseId']!,
          lessonId: state.pathParameters['lessonId']!,
        ),
      ),
    ],
  );
});