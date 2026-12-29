import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/routes.dart';

import 'helpers/fake_courses_remote_datasource.dart';
import 'widget_test.dart' show pumpApp;

Future<void> pullToRefresh(WidgetTester tester, Finder target) async {
  await tester.fling(target, const Offset(0, 400), 1000);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.byType(RefreshProgressIndicator), findsOneWidget);
  await tester.pumpAndSettle();
  expect(find.byType(RefreshProgressIndicator), findsNothing);
}

void main() {
  late FakeCoursesRemoteDataSource remote;
  setUp(() => remote = FakeCoursesRemoteDataSource());

  for (final (route, text) in [
    (AppRoutes.home, 'Ready to continue learning?'),
    (AppRoutes.courses, 'Physics Fundamentals'),
    (AppRoutes.downloads, 'Introduction to motion'),
    (AppRoutes.course('physics'), 'Physics Fundamentals'),
  ]) {
    testWidgets('$route can be pulled to refresh', (tester) async {
      await pumpApp(tester, at: route, coursesRemote: remote);
      // Slow enough to see the refresh indicator.
      remote.delay = const Duration(seconds: 1);
      await pullToRefresh(tester, find.text(text));
      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('refresh keeps changes and works when empty', (tester) async {
    await pumpApp(tester, at: AppRoutes.downloads, coursesRemote: remote);
    // Slow enough to see the refresh indicator.
    remote.delay = const Duration(seconds: 1);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }
    await pullToRefresh(tester, find.text('No downloaded videos'));
    expect(find.text('No downloaded videos'), findsOneWidget);
  });
}
