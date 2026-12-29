import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/app.dart';
import 'package:learn_sync/core/storage/token_storage.dart';
import 'package:learn_sync/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:learn_sync/features/courses/presentation/viewmodels/courses_viewmodel.dart';

import '../../helpers/fake_token_storage.dart';
import '../../helpers/test_overrides.dart';

void main() {
  testWidgets('home shows courses offline before the profile loads', (
    tester,
  ) async {
    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(isConnected: false),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage('token-1')),
        // Never completes, like a request on a dead connection.
        userProfileProvider.overrideWith(
          (ref) => Stream.fromFuture(Completer<Never>().future),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LearnSyncApp(),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Continue Learning'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);

    await container
        .read(coursesViewModelProvider.notifier)
        .setCompleted('physics-3', completed: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.text('Offline • Progress saved on this device'),
      findsOneWidget,
    );
  });
}
