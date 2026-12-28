import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        // Temporary: replace with LoginScreen
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('Login'))),
      ),
    ],
  );
});
