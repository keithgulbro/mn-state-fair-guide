import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/home/home_screen.dart';
import 'fair_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => FairShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            name: 'home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/map',
            name: 'map',
            builder: (context, state) => const _Placeholder(label: 'Map'),
          ),
          GoRoute(
            path: '/directory',
            name: 'directory',
            builder: (context, state) =>
                const _Placeholder(label: 'Directory'),
          ),
          GoRoute(
            path: '/ask',
            name: 'ask',
            builder: (context, state) =>
                const _Placeholder(label: 'Ask the Fair'),
          ),
          GoRoute(
            path: '/today',
            name: 'today',
            builder: (context, state) => const _Placeholder(label: 'Today'),
          ),
        ],
      ),
    ],
  );
});

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(label)),
      body: Center(
        child: Text(
          '$label — coming online soon',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
