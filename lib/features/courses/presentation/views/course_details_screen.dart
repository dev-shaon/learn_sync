import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_message.dart';
import '../viewmodels/courses_viewmodel.dart';
import '../widgets/course_progress.dart';
import '../widgets/course_thumbnail.dart';
import '../widgets/courses_refresh.dart';
import '../widgets/delete_download_dialog.dart';
import '../widgets/lesson_tile.dart';

class CourseDetailsScreen extends ConsumerWidget {
  const CourseDetailsScreen({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider(courseId));
    if (course == null) {
      return Scaffold(
        appBar: AppBar(),
        body: StatusMessage(
          icon: Icons.error_outline,
          title: 'Course not found',
          message: 'This course is not in your library.',
          actionLabel: 'Go to My Courses',
          onAction: () => context.go(AppRoutes.courses),
        ),
      );
    }

    final theme = Theme.of(context);
    final viewModel = ref.read(coursesViewModelProvider.notifier);
    final nextLesson = course.nextLesson;

    void openLesson(String lessonId) =>
        context.push(AppRoutes.lesson(course.id, lessonId));

    return Scaffold(
      appBar: AppBar(title: const Text('Course Details')),
      body: CoursesRefresh(
        child: ContentWidth(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              const CourseThumbnail(),
              const SizedBox(height: 16),
              Text(course.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(course.description, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              CourseProgress(value: course.progress),
              const SizedBox(height: 4),
              Text(
                '${course.completedCount} of ${course.lessons.length} '
                'lessons completed',
                style: theme.textTheme.bodySmall,
              ),
              if (nextLesson != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => openLesson(nextLesson.id),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    course.progress == 1
                        ? 'Watch again'
                        : course.isInProgress
                        ? 'Continue learning'
                        : 'Start course',
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const SectionHeader(title: 'Lessons'),
              for (final (index, lesson) in course.lessons.indexed)
                LessonTile(
                  number: index + 1,
                  lesson: lesson,
                  onTap: () => openLesson(lesson.id),
                  onDownload: () => viewModel.download(lesson.id),
                  onCancelDownload: () => viewModel.removeDownload(lesson.id),
                  onDeleteDownload: () =>
                      confirmDeleteDownload(context, ref, lesson),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
