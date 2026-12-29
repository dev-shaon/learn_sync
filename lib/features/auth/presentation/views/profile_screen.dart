import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/widgets/content_width.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../viewmodels/logout_viewmodel.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final isLoggingOut = ref.watch(logoutViewModelProvider);
    final colors = Theme.of(context).colorScheme;

    Future<void> logout() async {
      if (!await _confirmLogout(context)) return;
      try {
        await ref.read(logoutViewModelProvider.notifier).logout();
        if (context.mounted) context.go(AppRoutes.login);
      } on Failure catch (failure) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: ContentWidth(
          child: Column(
            children: [
              Expanded(
                child: profile.when(
                  data: (profile) => _ProfileDetails(profile: profile),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => _ProfileError(
                    message: error is Failure
                        ? error.message
                        : 'Could not load profile.',
                    onRetry: () => ref.invalidate(userProfileProvider),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                    ),
                    onPressed: isLoggingOut ? null : logout,
                    icon: isLoggingOut
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout),
                    label: const Text('Log out'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> _confirmLogout(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text(
        'Your progress and downloads stay on this device for your next login. '
        'They are deleted if another account logs in here.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Yes, log out'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

class _ProfileDetails extends StatelessWidget {
  const _ProfileDetails({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = profile.name.trim();
    final joined = MaterialLocalizations.of(context)
        .formatShortDate(profile.createdAt.toLocal());

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      children: [
        Center(
          child: CircleAvatar(
            radius: 40,
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: theme.textTheme.headlineMedium,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          profile.name,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 24),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (icon, label, value) in [
                (Icons.email_outlined, 'Email', profile.email),
                (Icons.badge_outlined, 'Role', profile.role),
                (
                  Icons.verified_user_outlined,
                  'Status',
                  profile.isActive ? 'Active' : 'Inactive',
                ),
                (Icons.calendar_today_outlined, 'Joined', joined),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(label, style: theme.textTheme.bodySmall),
                  subtitle: Text(value, style: theme.textTheme.bodyLarge),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
