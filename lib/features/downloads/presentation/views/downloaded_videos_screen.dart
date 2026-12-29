import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/status_message.dart';
import '../../../courses/presentation/viewmodels/courses_viewmodel.dart';
import '../../../courses/presentation/widgets/courses_refresh.dart';
import '../../../courses/presentation/widgets/delete_download_dialog.dart';

class DownloadedVideosScreen extends ConsumerWidget {
  const DownloadedVideosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(downloadedLessonsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Downloaded Videos')),
      body: CoursesRefresh(
        child: downloads.isEmpty
            ? StatusMessage(
                icon: Icons.download_outlined,
                title: 'No downloaded videos',
                message:
                    'Download lessons from a course to watch them offline.',
                actionLabel: 'Browse my courses',
                onAction: () => context.go(AppRoutes.courses),
              )
            : ContentWidth(
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  itemCount: downloads.length,
                  itemBuilder: (context, index) {
                    final (:course, :lesson) = downloads[index];
                    return Card.outlined(
                      margin: const EdgeInsets.only(bottom: 12),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const Icon(
                          Icons.play_circle_outline,
                          size: 40,
                        ),
                        title: Text(lesson.title),
                        subtitle: Text(
                          '${course.title}\n'
                          '${formatDuration(lesson.duration)}'
                          '${lesson.sizeMb > 0 ? ' • ${lesson.sizeMb} MB' : ''}',
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: 'Delete ${lesson.title}',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () =>
                              confirmDeleteDownload(context, ref, lesson),
                        ),
                        onTap: () => context.push(
                          AppRoutes.lesson(course.id, lesson.id),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
