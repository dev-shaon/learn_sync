import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/status_message.dart';
import '../../../courses/presentation/viewmodels/courses_viewmodel.dart';
import '../../../courses/presentation/widgets/lesson_text.dart';
import '../widgets/lesson_player.dart';

class VideoPlayerScreen extends ConsumerWidget {
  const VideoPlayerScreen({
    super.key,
    required this.courseId,
    required this.lessonId,
  });

  final String courseId;
  final String lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider(courseId));
    final lesson = course?.lessonById(lessonId);
    if (course == null || lesson == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const StatusMessage(
          icon: Icons.error_outline,
          title: 'Lesson not found',
          message: 'This lesson is not in your library.',
        ),
      );
    }

    final theme = Theme.of(context);
    final viewModel = ref.read(coursesViewModelProvider.notifier);

    void toggleCompleted() =>
        viewModel.setCompleted(lesson.id, completed: !lesson.isCompleted);

    return Scaffold(
      appBar: AppBar(title: Text(course.title)),
      body: ContentWidth(
        child: ListView(
          children: [
            if (!lesson.isArticle)
              LessonPlayer(
                key: ValueKey(lesson.id),
                lesson: lesson,
                onPositionChanged: (p) => viewModel.savePosition(lesson.id, p),
              ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(lesson.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  if (lesson.isArticle)
                    LessonText(lesson.content ?? 'This lesson has no text yet.')
                  else
                    Row(
                      children: [
                        Icon(
                          lesson.isDownloaded
                              ? Icons.download_done
                              : Icons.wifi,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            lesson.isDownloaded
                                ? 'Available offline'
                                : 'Online video',
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 24),
                  if (lesson.isCompleted)
                    OutlinedButton.icon(
                      onPressed: toggleCompleted,
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Completed'),
                    )
                  else
                    FilledButton(
                      onPressed: toggleCompleted,
                      child: const Text('Mark as completed'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
