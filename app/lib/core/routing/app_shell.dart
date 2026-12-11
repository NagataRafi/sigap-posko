import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../theme/design_tokens.dart';
import 'app_routes.dart';

/// Shell navigasi utama SIGAP-Posko.
///
/// - Mobile (`< 840dp`): Bottom Navigation 4 item (`Beranda`, `Peta`, `Checklist`, `Posko`).
/// - Web/Desktop (`>= 840dp`): Sidebar `NavigationRail` responsif dengan pintasan Validator & Tentang.
class AppShell extends StatelessWidget {
  const AppShell({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  void _onSelectBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide =
        MediaQuery.sizeOf(context).width >= AppBreakpoints.webDesktop;

    if (!isWide) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onSelectBranch,
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined, semanticLabel: 'Beranda'),
              selectedIcon: Icon(Icons.home, semanticLabel: 'Beranda'),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined, semanticLabel: 'Peta'),
              selectedIcon: Icon(Icons.map, semanticLabel: 'Peta'),
              label: 'Peta',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist_outlined, semanticLabel: 'Checklist'),
              selectedIcon: Icon(Icons.checklist, semanticLabel: 'Checklist'),
              label: 'Checklist',
            ),
            NavigationDestination(
              icon: Icon(Icons.local_hospital_outlined, semanticLabel: 'Posko'),
              selectedIcon: Icon(Icons.local_hospital, semanticLabel: 'Posko'),
              label: 'Posko',
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: MediaQuery.sizeOf(context).width >= 1100,
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onSelectBranch,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
              child: Text(
                'SIGAP-Posko',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Validator Relawan',
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        onPressed: () => context.push(AppRoutes.validator),
                        icon: const Icon(
                          Icons.verified_user_outlined,
                          semanticLabel: 'Validator Relawan',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tentang & Atribusi',
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        onPressed: () => context.push(AppRoutes.about),
                        icon: const Icon(
                          Icons.info_outline,
                          semanticLabel: 'Tentang & Atribusi',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            destinations: const <NavigationRailDestination>[
              NavigationRailDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: Text('Beranda'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map),
                label: Text('Peta'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.checklist_outlined),
                selectedIcon: Icon(Icons.checklist),
                label: Text('Checklist'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.local_hospital_outlined),
                selectedIcon: Icon(Icons.local_hospital),
                label: Text('Posko'),
              ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}
