import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/glass.dart';
import '../widgets/state_views.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'saved_screen.dart';
import 'submit_screen.dart';

/// The app shell: four destinations plus one primary action.
///
/// The bar holds only real destinations, so every tab means "go somewhere".
/// Adding a spot lives *inside* the bar, in a raised centre slot: the one
/// control that must be reachable one-handed from every tab, and the one
/// element allowed to break the glass.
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

class _RootShellState extends State<RootShell> with TickerProviderStateMixin {
  /// Screen index, identical to the bar's destination index.
  int _index = 0;

  /// Screens are built the first time they are visited. An IndexedStack would
  /// otherwise build and keep alive the map, its tiles and every animation
  /// while the user is on Home.
  final Set<int> _built = {0};

  late final AnimationController _tabController;
  late final Animation<double> _tabFade;
  late final Animation<double> _tabScale;

  /// One-shot lift for the floating bar, played once when the shell first
  /// builds. Kept here rather than in the bar so it starts with the shell and
  /// is skipped under reduced motion in one place.
  late final AnimationController _barEntrance;
  bool _barEntranceStarted = false;

  static const _screens = <Widget>[
    HomeScreen(),
    MapScreen(),
    SavedScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: AppMotion.quick,
      value: 1,
    );
    _tabFade = CurvedAnimation(
      parent: _tabController,
      curve: AppMotion.easeOut,
    );
    // Begins oversized and settles to 1.0: the incoming screen lands rather
    // than grows into place.
    _tabScale = Tween<double>(begin: 1.012, end: 1.0).animate(_tabFade);
    _barEntrance = AnimationController(
      vsync: this,
      duration: AppMotion.layout,
    );
    RootShell._tabOpener = _selectTab;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs again if the system's motion setting changes mid-session, so the
    // bar can never be left parked at opacity 0 by a preference it started
    // under.
    if (MediaQuery.disableAnimationsOf(context)) {
      _barEntrance.value = 1;
      _barEntranceStarted = true;
      return;
    }
    if (_barEntranceStarted) return;
    _barEntranceStarted = true;
    _barEntrance.forward();
  }

  /// The bar rises 24px into place on first build; reduced motion gets the
  /// finished bar with no travel at all.
  Widget _withBarEntrance(Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(
      opacity: _barEntrance,
      child: AnimatedBuilder(
        animation: _barEntrance,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, 24 * (1 - _barEntrance.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }

  void _openSubmit() {
    Navigator.of(context).push(AppMotion.slideUpModal(const SubmitScreen()));
  }

  /// Switches tab and replays a short fade + lift.
  void _selectTab(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      _built.add(index);
    });
    _tabController.forward(from: 0.4);
  }

  /// Scrollable tabs stop this far above the floating bar. The map is
  /// full-bleed and sets its own inset, so it is never padded here.
  static const _paddedTabs = {0, 2, 3};

  Widget _tabScreen(int i) {
    final screen = _screens[i];
    if (!_paddedTabs.contains(i)) return screen;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.navBarClearance),
      child: screen,
    );
  }

  Widget _animatedScreen() {
    final stack = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _screens.length; i++)
          if (_built.contains(i))
            TickerMode(enabled: i == _index, child: _tabScreen(i))
          else
            const SizedBox.shrink(),
      ],
    );
    if (MediaQuery.disableAnimationsOf(context)) return stack;
    return FadeTransition(
      opacity: _tabFade,
      child: ScaleTransition(scale: _tabScale, child: stack),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _barEntrance.dispose();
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
                  const VerticalDivider(width: 1, color: AppColors.hairline),
                  Expanded(child: _animatedScreen()),
                ],
              ),
            );
          }

          return Scaffold(
            backgroundColor: AppColors.background,
            extendBody: true,
            body: _animatedScreen(),
            bottomNavigationBar: _withBarEntrance(
              _NavBar(
                selectedIndex: _index,
                onSelect: _selectTab,
                onAdd: _openSubmit,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A destination on the bar. Its index is also the screen index.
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

/// The bottom bar: a floating glass capsule, four destinations, and Add
/// breaking through its top edge.
///
/// `SafeArea` first so the gesture inset is absorbed outside the capsule, then
/// a lift so the capsule touches no edge, then a stack that reserves the Add
/// disc's overhang as the bar's own top padding — the disc escapes the
/// material without ever escaping the layout box, so the body's inset stays
/// predictable.
class _NavBar extends StatefulWidget {
  const _NavBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onAdd,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  static const destinations = <_Destination>[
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
  State<_NavBar> createState() => _NavBarState();
}

/// The bar's state: it owns the spring that slides one lit slot from icon to
/// icon, so switching tabs reads as movement rather than a colour swap.
class _NavBarState extends State<_NavBar> with SingleTickerProviderStateMixin {
  /// Snappy, with no visible bounce: this is the damping *ratio* ζ = 0.85.
  /// The plan's `damping: 0.85` is the coefficient form — with stiffness 300
  /// that is ζ ≈ 0.024, a spring that rings for ~16s and, cut off at the cap,
  /// stops at 52% of its travel (measured, not guessed).
  static final SpringDescription _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 300,
    ratio: 0.85,
  );

  static final SpringSimulation _simulation = SpringSimulation(
    _spring,
    0,
    1,
    0,
  );

  /// The spring's arrival time, computed once: it is both the controller's
  /// duration and the window the simulation is sampled over, so the two
  /// cannot drift apart.
  late final Duration _settle = AppMotion.springSettle(_spring);

  late final AnimationController _indicator;

  /// Left edge of the indicator as last painted, in capsule coordinates: the
  /// point a new slide starts from, so interrupting a slide in flight never
  /// jumps the pill backwards.
  double? _lastLeft;
  double _slideFrom = 0;
  bool _slidePending = false;

  @override
  void initState() {
    super.initState();
    // Starts at rest, already lit on the selected slot.
    _indicator = AnimationController(vsync: this, duration: _settle, value: 1);
  }

  @override
  void didUpdateWidget(covariant _NavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) return;
    _slidePending = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _indicator.value = 1;
    } else {
      _indicator.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _indicator.dispose();
    super.dispose();
  }

  /// Where the spring has reached: 0 until it starts, and exactly 1 at rest
  /// so the pill lands dead centre on the icon rather than within epsilon of
  /// it.
  double get _progress {
    if (_indicator.value >= 1) return 1;
    final seconds =
        _indicator.value * _settle.inMicroseconds / Duration.microsecondsPerSecond;
    return _simulation.x(seconds);
  }

  /// The lit slot: a pill riding the spring from wherever it last painted to
  /// the newly selected icon's centre.
  ///
  /// Painted *behind* the row, inside the capsule's clip, so the icon it
  /// lights always sits on top of it.
  Widget _indicatorLayer(List<double> centres) {
    return AnimatedBuilder(
      animation: _indicator,
      builder: (context, _) {
        final target =
            centres[widget.selectedIndex] - AppLayout.navIndicatorW / 2;
        _lastLeft ??= target;
        if (_slidePending) {
          _slideFrom = _lastLeft!;
          _slidePending = false;
        }
        final left = _slideFrom + (target - _slideFrom) * _progress;
        _lastLeft = left;
        return Transform.translate(
          offset: Offset(left, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: AppLayout.navIndicatorW,
              height: AppLayout.navIndicatorH,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.16),
                    width: 0.9,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget item(int i) => _NavItem(
      destination: _NavBar.destinations[i],
      selected: widget.selectedIndex == i,
      onTap: () => widget.onSelect(i),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppLayout.navBarSideMargin,
          0,
          AppLayout.navBarSideMargin,
          AppLayout.navBarLift,
        ),
        child: SizedBox(
          height: AppLayout.navBarHeight + AppLayout.navBarAddOverhang,
          child: Stack(
            children: [
              Positioned(
                top: AppLayout.navBarAddOverhang,
                left: 0,
                right: 0,
                height: AppLayout.navBarHeight,
                child: GlassPanel(
                  tone: GlassTone.strong,
                  form: GlassForm.blur,
                  borderRadius: AppLayout.navBarHeight / 2,
                  blur: 24,
                  padding: EdgeInsets.zero,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Four equal slots either side of the Add gap — the
                      // same arithmetic the Row below lays out, so the pill
                      // and the icon it lights share a centre by
                      // construction. The test asserts that alignment.
                      final slot =
                          (constraints.maxWidth - AppLayout.addButtonSize) / 4;
                      final centres = <double>[
                        slot * 0.5,
                        slot * 1.5,
                        slot * 2.5 + AppLayout.addButtonSize,
                        slot * 3.5 + AppLayout.addButtonSize,
                      ];
                      return Stack(
                        fit: StackFit.passthrough,
                        children: [
                          Positioned(
                            top: AppLayout.navIndicatorTop,
                            left: 0,
                            right: 0,
                            height: AppLayout.navIndicatorH,
                            child: _indicatorLayer(centres),
                          ),
                          Row(
                            children: [
                              Expanded(child: item(0)),
                              Expanded(child: item(1)),
                              const SizedBox(width: AppLayout.addButtonSize),
                              Expanded(child: item(2)),
                              Expanded(child: item(3)),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: AppLayout.addButtonSize,
                child: Center(child: _AddButton(onTap: widget.onAdd)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One destination: an icon slot the bar's shared indicator slides behind,
/// and a label that never changes size between states so the bar cannot
/// twitch when switching.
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
                // The icon box keeps the item's exact historical geometry
                // (28px + 3px gap + label, centred in the capsule) so the
                // shared indicator's own numbers still land on the glyph.
                SizedBox(
                  height: 28,
                  child: Center(
                    child: Icon(
                      selected ? destination.activeIcon : destination.icon,
                      color: color,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: selected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.1,
                    letterSpacing: 0.1,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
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

/// The primary action: the app's white treatment on a disc that rises through
/// the bar's top edge.
///
/// A plain control rather than a FloatingActionButton — the bar owns it now,
/// and the wide rail's `leading` shares the same widget.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add a spot',
      child: PressButton(
        onTap: onTap,
        child: Container(
          width: AppLayout.addButtonSize,
          height: AppLayout.addButtonSize,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.action,
            boxShadow: [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.add_rounded,
            size: 28,
            color: AppColors.onAction,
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
      // Flat: the rail sits beside the content over a static background,
      // so a blur there would sample one colour and change no pixel.
      form: GlassForm.flat,
      tone: GlassTone.subtle,
      borderRadius: 0,
      padding: EdgeInsets.zero,
      shadows: const [],
      child: NavigationRail(
        backgroundColor: Colors.transparent,
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelect,
        labelType: NavigationRailLabelType.all,
        indicatorColor: AppColors.accentSoft,
        selectedIconTheme: const IconThemeData(color: AppColors.accent, size: 24),
        unselectedIconTheme: const IconThemeData(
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
          child: _AddButton(onTap: onAdd),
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
