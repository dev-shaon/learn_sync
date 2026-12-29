import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_message.dart';
import '../../domain/entities/lesson.dart';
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
    final isOffline = !(ref.watch(isConnectedProvider).value ?? true);

    void openLesson(String lessonId) =>
        context.push(AppRoutes.lesson(course.id, lessonId));

    Future<void> download(Lesson lesson) async {
      // The student may have left this screen when the download fails.
      final messenger = ScaffoldMessenger.of(context);
      try {
        await viewModel.download(lesson.id);
      } on Failure catch (failure) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '"${lesson.title}" was not downloaded. ${failure.message}',
              ),
            ),
          );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Course Details')),
      body: CoursesRefresh(
        child: ContentWidth(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              CourseThumbnail(url: course.thumbnailUrl),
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
              if (course.lessons.isEmpty) _MissingLessons(courseId: course.id),
              for (final (index, lesson) in course.lessons.indexed)
                LessonTile(
                  number: index + 1,
                  lesson: lesson,
                  onTap: () => openLesson(lesson.id),
                  isOffline: isOffline,
                  onDownload: () => download(lesson),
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

/// Loads the lessons of a course that has none on this device yet.
class _MissingLessons extends ConsumerWidget {
  const _MissingLessons({required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref.watch(loadLessonsProvider(courseId));
    if (lessons.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!lessons.hasError) return const Text('This course has no lessons yet.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(switch (lessons.error) {
          Failure(:final message) => message,
          _ => 'Could not load the lessons.',
        }),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => ref.invalidate(loadLessonsProvider(courseId)),
          child: const Text('Try again'),
        ),
      ],
    );
  }
}
