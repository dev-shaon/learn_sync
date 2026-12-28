import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../courses/domain/entities/course.dart';
import '../../../courses/presentation/viewmodels/courses_viewmodel.dart';
import '../../../courses/presentation/widgets/course_card.dart';
import '../../../courses/presentation/widgets/course_progress.dart';
import '../../../courses/presentation/widgets/course_thumbnail.dart';
import '../../../courses/presentation/widgets/courses_refresh.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final name = ref.watch(studentNameProvider);
    final courses = ref.watch(coursesViewModelProvider);
    final downloadCount = ref.watch(downloadedLessonsProvider).length;
    final current = courses.where((c) => c.isInProgress).firstOrNull;

    return Scaffold(
      body: SafeArea(
        child: CoursesRefresh(
          child: ContentWidth(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                Text('Hello, $name', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 4),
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
                if (courses.isEmpty)
                  const Text('Courses you purchase will appear here.'),
                for (final course in courses.take(3))
                  CourseCard(course: course),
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
            const CourseThumbnail(),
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
