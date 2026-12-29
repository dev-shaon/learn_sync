import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/status_message.dart';
import '../viewmodels/courses_viewmodel.dart';
import '../widgets/course_card.dart';
import '../widgets/courses_refresh.dart';

class MyCoursesScreen extends ConsumerStatefulWidget {
  const MyCoursesScreen({super.key});

  @override
  ConsumerState<MyCoursesScreen> createState() => _MyCoursesScreenState();
}

class _MyCoursesScreenState extends ConsumerState<MyCoursesScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearSearch() => setState(_search.clear);

  @override
  Widget build(BuildContext context) {
    final coursesAsync = ref.watch(coursesViewModelProvider);
    final courses = ref.watch(coursesProvider);
    final query = _search.text.trim().toLowerCase();
    final results = courses
        .where((c) => c.title.toLowerCase().contains(query))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('My Courses')),
      body: ContentWidth(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Search courses',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: _clearSearch,
                        ),
                ),
              ),
            ),
            Expanded(
              child: CoursesRefresh(
                child: coursesAsync.isLoading && !coursesAsync.hasValue
                    ? const Center(child: CircularProgressIndicator())
                    : coursesAsync.hasError
                    ? StatusMessage(
                        icon: Icons.error_outline,
                        title: 'Could not load courses',
                        message: switch (coursesAsync.error) {
                          Failure(:final message) => message,
                          _ => 'Something went wrong on this device.',
                        },
                        actionLabel: 'Try again',
                        onAction: () =>
                            ref.invalidate(coursesViewModelProvider),
                      )
                    : courses.isEmpty
                    ? const StatusMessage(
                        icon: Icons.menu_book_outlined,
                        title: 'No courses yet',
                        message: 'Courses you purchase will appear here.',
                      )
                    : results.isEmpty
                    ? StatusMessage(
                        icon: Icons.search_off,
                        title: 'No matching courses',
                        message: 'Try a different course title.',
                        actionLabel: 'Clear search',
                        onAction: _clearSearch,
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        itemCount: results.length,
                        itemBuilder: (_, i) => CourseCard(course: results[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
