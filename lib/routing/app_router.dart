import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ai_assistant/ask_screen.dart';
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
            builder: (context, state) {
              final focusId = state.uri.queryParameters['focus'];
              return MapScreen(initialFocusId: focusId);
            },
          ),
          GoRoute(
            path: '/directory',
            name: 'directory',
            builder: (context, state) => const DirectoryScreen(),
          ),
          GoRoute(
            path: '/ask',
            name: 'ask',
            builder: (context, state) => const AskScreen(),
          ),
          GoRoute(
            path: '/today',
            name: 'today',
            builder: (context, state) => const TodayScreen(),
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
      ),
    ],
  );
});
