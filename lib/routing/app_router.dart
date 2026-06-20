import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ai_assistant/ask_screen.dart';
import '../features/directory/detail_screen.dart';
import '../features/directory/directory_screen.dart';
import '../features/home/home_screen.dart';
import '../features/map/map_screen.dart';
import '../features/plan/plan_screen.dart';
import '../features/news/news_screen.dart';
import '../features/personas/persona_picker_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/today/today_screen.dart';
import 'fair_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      // Bottom-nav shell: each branch keeps its own Navigator stack so that,
      // e.g., an open detail in Directory survives a hop to Map and back.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            FairShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                name: 'home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/map',
                name: 'map',
                builder: (context, state) {
                  final focusId = state.uri.queryParameters['focus'];
                  return MapScreen(initialFocusId: focusId);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/directory',
                name: 'directory',
                builder: (context, state) => DirectoryScreen(
                  initialQuery: state.uri.queryParameters['q'],
                  initialVendorId: state.uri.queryParameters['vendor'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ask',
                name: 'ask',
                builder: (context, state) => const AskScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                name: 'today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
        ],
      ),
      // Stacked / overlay routes: pushed above the shell, outside the branches.
      GoRoute(
        path: '/detail',
        name: 'detail',
        builder: (context, state) {
          final payload = state.extra;
          if (payload == null) {
            return const Scaffold(
              body: Center(child: Text('No details available.')),
            );
          }
          return DetailScreen(payload: payload);
        },
      ),
      GoRoute(
        path: '/news',
        name: 'news',
        builder: (context, state) => const NewsScreen(),
      ),
      GoRoute(
        path: '/persona',
        name: 'persona',
        builder: (context, state) => const PersonaPickerScreen(),
      ),
      GoRoute(
        path: '/plan',
        builder: (context, state) => const PlanScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
    // Unknown deep links (and bad /detail extras) land here instead of the raw
    // GoError page.
    errorBuilder: (context, state) => _NotFoundScreen(uri: state.uri),
  );
});

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.uri});
  final Uri uri;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Not found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.travel_explore_rounded,
                  size: 56, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 16),
              Text("We couldn't find that page",
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                'The link "${uri.path}" doesn\'t lead anywhere in the app.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.home_rounded),
                label: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
