import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/lesson.dart';
import '../viewmodels/courses_viewmodel.dart';

/// Asks for confirmation, then removes the lesson's download.
Future<void> confirmDeleteDownload(
  BuildContext context,
  WidgetRef ref,
  Lesson lesson,
) async {
  final viewModel = ref.read(coursesViewModelProvider.notifier);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete download?'),
      content: Text(
        '"${lesson.title}" will no longer be available offline. '
        'Your progress is kept.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed ?? false) viewModel.removeDownload(lesson.id);
}
