import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/shimmer.dart';
import '../../../auth/data/models/user_profile.dart';
import '../../../auth/data/repositories/auth_repository_impl.dart';
import '../../../courses/domain/entities/course.dart';
import '../../../courses/presentation/viewmodels/courses_viewmodel.dart';
import '../../../courses/presentation/widgets/course_card.dart';
import '../../../courses/presentation/widgets/course_progress.dart';
import '../../../courses/presentation/widgets/course_thumbnail.dart';
import '../../../courses/presentation/widgets/courses_refresh.dart';
import '../widgets/home_shimmer.dart';
import '../widgets/saved_changes_pill.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profileAsync = ref.watch(userProfileProvider);
    final coursesAsync = ref.watch(coursesViewModelProvider);
    final courses = ref.watch(coursesProvider);
    final downloadCount = ref.watch(downloadedLessonsProvider).length;
    final isFirstLoad = coursesAsync.isLoading && !coursesAsync.hasValue;
    final current = courses.where((c) => c.isInProgress).firstOrNull;

    return Scaffold(
      body: SafeArea(
        child: CoursesRefresh(
          child: ContentWidth(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.push(AppRoutes.profile),
                  child: _ProfileHeader(
                    profileAsync: profileAsync,
                    onRetry: () => ref.invalidate(userProfileProvider),
                  ),
                ),
                const SavedChangesPill(),
                const SizedBox(height: 8),
                if (isFirstLoad)
                  const HomeShimmer()
                else ...[
                  Text(
                    'Ready to continue learning?',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (current != null) ...[
                    const SectionHeader(title: 'Continue Learning'),
                    _ContinueLearningCard(course: current),
                    const SizedBox(height: 16),
                  ],
                  Card.outlined(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: const Icon(Icons.download_done),
                      title: const Text('Downloaded Videos'),
                      subtitle: Text(
                        downloadCount == 1
                            ? '1 video available offline'
                            : '$downloadCount videos available offline',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.downloads),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'My Courses',
                    actionLabel: 'See all',
                    onAction: () => context.go(AppRoutes.courses),
                  ),
                  if (coursesAsync.hasError) ...[
                    Text(switch (coursesAsync.error) {
                      Failure(:final message) => message,
                      _ => 'Could not load your courses.',
                    }),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () =>
                            ref.invalidate(coursesViewModelProvider),
                        child: const Text('Try again'),
                      ),
                    ),
                  ] else if (coursesAsync.hasValue && courses.isEmpty)
                    const Text('Courses you purchase will appear here.'),
                  for (final course in courses.take(3))
                    CourseCard(course: course),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContinueLearningCard extends StatelessWidget {
  const _ContinueLearningCard({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lesson = course.nextLesson!;

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CourseThumbnail(url: course.thumbnailUrl),
            const SizedBox(height: 16),
            Text(course.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Next: ${lesson.title}', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            CourseProgress(value: course.progress),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () =>
                  context.push(AppRoutes.lesson(course.id, lesson.id)),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Resume lesson'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profileAsync, required this.onRetry});

  final AsyncValue<UserProfile> profileAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return profileAsync.when(
      data: (profile) {
        final initial = profile.name.trim().isEmpty
            ? '?'
            : profile.name.trim()[0].toUpperCase();

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 24,
              child: Text(initial, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, ${profile.name}',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    profile.email,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _ProfileBadge(label: profile.role),
                      _ProfileBadge(
                        label: profile.isActive ? 'Active' : 'Inactive',
                        isHighlighted: profile.isActive,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => const _ProfileHeaderShimmer(),
      error: (error, _) {
        final message = error is Failure
            ? error.message
            : 'Could not load profile.';
        return Row(
          children: [
            const CircleAvatar(radius: 24, child: Icon(Icons.person_outline)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hello, Student', style: theme.textTheme.headlineSmall),
                  Text(
                    message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Retry loading profile',
              icon: const Icon(Icons.refresh),
              onPressed: onRetry,
            ),
          ],
        );
      },
    );
  }
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.label, this.isHighlighted = false});

  final String label;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isHighlighted
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: isHighlighted
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ProfileHeaderShimmer extends StatelessWidget {
  const _ProfileHeaderShimmer();

  @override
  Widget build(BuildContext context) {
    return const Shimmer(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(width: 48, height: 48, radius: 24),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: 180, height: 22),
                SizedBox(height: 6),
                ShimmerBox(width: 210, height: 14),
                SizedBox(height: 8),
                Row(
                  children: [
                    ShimmerBox(width: 64, height: 20, radius: 12),
                    SizedBox(width: 8),
                    ShimmerBox(width: 56, height: 20, radius: 12),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
