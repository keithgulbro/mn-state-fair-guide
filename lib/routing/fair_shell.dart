import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Persistent bottom-navigation shell wrapping the five primary destinations.
///
/// Destinations were chosen to align with the documented personas:
///   - Home    : "what's happening right now" digest
///   - Map     : spatial discovery (you-are-here, vendors, restrooms)
///   - Directory: keyword search across everything
///   - Ask     : voice/text AI guide ("how do I get to Sweet Martha's?")
///   - Today   : today's events, concerts, special days
class FairShell extends StatelessWidget {
  const FairShell({super.key, required this.navigationShell});

  /// The shell created by [StatefulShellRoute.indexedStack]; it owns the
  /// per-branch Navigator stacks and the currently displayed branch.
  final StatefulNavigationShell navigationShell;

  static const _destinations = <_Dest>[
    _Dest('/', 'Home', Symbols.cottage_rounded, Symbols.cottage_rounded),
    _Dest('/map', 'Map', Symbols.map_rounded, Symbols.map_rounded),
    _Dest(
      '/directory',
      'Find',
      Symbols.travel_explore_rounded,
      Symbols.travel_explore_rounded,
    ),
    _Dest('/ask', 'Ask', Symbols.mic_rounded, Symbols.mic_rounded),
    _Dest('/today', 'Today', Symbols.event_rounded, Symbols.event_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (i) => navigationShell.goBranch(
          i,
          // Re-tapping the active tab pops it back to its branch root.
          initialLocation: i == navigationShell.currentIndex,
        ),
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon, fill: 1),
              label: d.label,
              tooltip: d.label,
            ),
        ],
      ),
    );
  }
}

class _Dest {
  const _Dest(this.path, this.label, this.icon, this.selectedIcon);
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
