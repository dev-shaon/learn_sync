import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../domain/entities/lesson.dart';

class LessonTile extends StatelessWidget {
  const LessonTile({
    super.key,
    required this.number,
    required this.lesson,
    required this.onTap,
    required this.onDownload,
    required this.onCancelDownload,
    required this.onDeleteDownload,
    this.isOffline = false,
  });

  final int number;
  final Lesson lesson;
  final VoidCallback onTap;
  final VoidCallback onDownload;
  final VoidCallback onCancelDownload;
  final VoidCallback onDeleteDownload;
  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = formatDuration(lesson.duration);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: lesson.isCompleted
          ? CircleAvatar(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              child: const Icon(Icons.check, semanticLabel: 'Completed'),
            )
          : CircleAvatar(
              backgroundColor: colors.surfaceContainerHighest,
              foregroundColor: colors.onSurfaceVariant,
              child: Text('$number'),
            ),
      title: Text(lesson.title),
      subtitle: Text(switch (lesson.downloadStatus) {
        _ when lesson.isArticle => 'Reading',
        DownloadStatus.downloading when isOffline =>
          'Waiting for internet • ${formatPercent(lesson.downloadProgress)}',
        DownloadStatus.downloading =>
          'Downloading ${formatPercent(lesson.downloadProgress)}',
        DownloadStatus.downloaded => '$duration • Downloaded',
        DownloadStatus.none =>
          lesson.sizeMb > 0 ? '$duration • ${lesson.sizeMb} MB' : duration,
      }),
      trailing: switch (lesson.downloadStatus) {
        // Its text is always on the device.
        _ when lesson.isArticle => null,
        DownloadStatus.none => IconButton(
          tooltip: 'Download ${lesson.title}',
          icon: const Icon(Icons.download_outlined),
          onPressed: onDownload,
        ),
        DownloadStatus.downloading => IconButton(
          tooltip: 'Cancel download of ${lesson.title}',
          icon: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(
                  value: lesson.downloadProgress,
                  strokeWidth: 3,
                  backgroundColor: colors.surfaceContainerHighest,
                ),
              ),
              const Icon(Icons.close, size: 16),
            ],
          ),
          onPressed: onCancelDownload,
        ),
        DownloadStatus.downloaded => IconButton(
          tooltip: 'Delete download of ${lesson.title}',
          icon: Icon(Icons.download_done, color: colors.primary),
          onPressed: onDeleteDownload,
        ),
      },
    );
  }
}
