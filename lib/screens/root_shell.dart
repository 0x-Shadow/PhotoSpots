import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/glass.dart';
import '../widgets/state_views.dart';
import '../widgets/ui_kit.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'saved_screen.dart';
import 'submit_screen.dart';

/// The app shell: four destinations on a floating glass bar, and no motion
/// between them. Screens switch instantly.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  /// Lets a deep link (e.g. a spot's mini-map) switch tabs and focus the map.
  static void Function(int index)? _tabOpener;

  static void openTab(int index) => _tabOpener?.call(index);

  static void openMapAt(LatLng point) {
    MapScreen.focusRequest.value = point;
    openTab(1);
  }

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  /// Screens are built the first time they are visited, so the map's tiles and
  /// timers never run while the user is on Home.
  final Set<int> _built = {0};

  static const _screens = <Widget>[
    HomeScreen(),
    MapScreen(),
    SavedScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    RootShell._tabOpener = _selectTab;
  }

  void _openSubmit() {
    Navigator.of(context).push(AppMotion.slideUpModal(const SubmitScreen()));
  }

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      _built.add(index);
    });
  }

  /// Scrollable tabs stop this far above the floating bar. The map is
  /// full-bleed and sets its own inset.
  static const _paddedTabs = {0, 2, 3};

  Widget _tabScreen(int i) {
    final screen = _screens[i];
    if (!_paddedTabs.contains(i)) return screen;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.navBarClearance),
      child: screen,
    );
  }

  Widget _screensStack() {
    return IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _screens.length; i++)
          if (_built.contains(i))
            TickerMode(enabled: i == _index, child: _tabScreen(i))
          else
            const SizedBox.shrink(),
      ],
    );
  }

  @override
  void dispose() {
    if (RootShell._tabOpener == _selectTab) RootShell._tabOpener = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.loading && state.spots.isEmpty) {
      return const Scaffold(body: LoadingView());
    }

    if (state.error != null && state.spots.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            message:
                'Check your connection and try again. Your saves are safe on '
                'this device.',
            onRetry: state.load,
          ),
        ),
      );
    }

    // Back from any secondary tab returns Home before it can close the app.
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _selectTab(0);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= kWideBreakpoint;

          if (wide) {
            return Scaffold(
              body: Row(
                children: [
                  _SideRail(
                    selectedIndex: _index,
                    onSelect: _selectTab,
                    onAdd: _openSubmit,
                  ),
                  VerticalDivider(width: 1, color: AppColors.hairline),
                  Expanded(child: _screensStack()),
                ],
              ),
            );
          }

          return Scaffold(
            backgroundColor: AppColors.background,
            extendBody: true,
            body: _screensStack(),
            bottomNavigationBar: _NavBar(
              selectedIndex: _index,
              onSelect: _selectTab,
              onAdd: _openSubmit,
            ),
          );
        },
      ),
    );
  }
}

class _Destination {
  const _Destination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// A single dock with four destinations and an integrated publish action.
class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onAdd,
  });
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  static const destinations = [
    _Destination(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Home',
    ),
    _Destination(
      icon: Icons.map_outlined,
      activeIcon: Icons.map_rounded,
      label: 'Map',
    ),
    _Destination(
      icon: Icons.bookmark_outline_rounded,
      activeIcon: Icons.bookmark_rounded,
      label: 'Saved',
    ),
    _Destination(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: SizedBox(
        height: AppLayout.navBarHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.hairline),
            boxShadow: AppShadows.control,
          ),
          child: Row(
            children: [
              for (var i = 0; i < destinations.length; i++) ...[
                if (i == 2)
                  SizedBox(
                    width: 54,
                    child: Center(child: _AddNavItem(onAdd: onAdd)),
                  ),
                Expanded(
                  child: _NavItem(
                    destination: destinations[i],
                    selected: selectedIndex == i,
                    onTap: () => onSelect(i),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _AddNavItem extends StatelessWidget {
  const _AddNavItem({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => PressButton(
    semanticLabel: 'Add a spot',
    onTap: onAdd,
    child: Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.navAdd,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(Icons.add_rounded, color: AppColors.onNavAdd, size: 26),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: PressButton(
        onTap: onTap,
        child: ExcludeSemantics(
          child: SizedBox(
            height: AppLayout.navBarHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: AppMotion.durationOf(context, AppMotion.instant),
                  curve: AppMotion.easeOut,
                  width: 40,
                  height: 28,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    selected ? destination.activeIcon : destination.icon,
                    color: color,
                    size: 21,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: color,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.selectedIndex,
    required this.onSelect,
    required this.onAdd,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelMedium!;
    return GlassPanel(
      form: GlassForm.flat,
      tone: GlassTone.subtle,
      borderRadius: 0,
      padding: EdgeInsets.zero,
      shadows: [],
      child: NavigationRail(
        backgroundColor: Colors.transparent,
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelect,
        labelType: NavigationRailLabelType.all,
        indicatorColor: AppColors.accentSoft,
        selectedIconTheme: IconThemeData(color: AppColors.accent, size: 24),
        unselectedIconTheme: IconThemeData(
          color: AppColors.textSecondary,
          size: 23,
        ),
        selectedLabelTextStyle: labelStyle.copyWith(
          color: AppColors.accent,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: labelStyle.copyWith(
          color: AppColors.textSecondary,
        ),
        leading: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: AppRoundButton(
            icon: Icons.add_rounded,
            label: 'Add a spot',
            onTap: onAdd,
            filled: true,
            size: AppLayout.addButtonSize,
            iconSize: 26,
          ),
        ),
        destinations: const [
          NavigationRailDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: Text('Home'),
          ),
          NavigationRailDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: Text('Map'),
          ),
          NavigationRailDestination(
            icon: Icon(Icons.bookmark_outline_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: Text('Saved'),
          ),
          NavigationRailDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: Text('Profile'),
          ),
        ],
      ),
    );
  }
}
