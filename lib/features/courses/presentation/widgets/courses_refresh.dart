import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure.dart';
import '../viewmodels/courses_viewmodel.dart';

/// Adds pull-to-refresh for course data. The scrollable [child] needs
/// [AlwaysScrollableScrollPhysics] so short content can be pulled too.
class CoursesRefresh extends ConsumerWidget {
  const CoursesRefresh({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() async {
      try {
        await ref.read(coursesViewModelProvider.notifier).refresh();
      } on Failure catch (failure) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }

    return RefreshIndicator(onRefresh: refresh, child: child);
  }
}
