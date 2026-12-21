import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/app_state.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/categories.dart';
import '../utils/format.dart';
import '../utils/navigation.dart';
import '../widgets/glass.dart';
import '../widgets/light_card.dart';
import '../widgets/place_card.dart';
import '../widgets/spot_image.dart';
import '../widgets/spot_row.dart';
import '../widgets/state_views.dart';
import '../widgets/ui_kit.dart';
import 'categories_screen.dart';
import 'root_shell.dart';
import 'search_screen.dart';
import 'spot_list_screen.dart';
import 'submit_screen.dart';

/// Home: a photograph first. The hero is the current best spot, the page's
/// headline sits on it, and every action the person came for — search, the
/// near list, today's light — follows below in the same order every time.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ranked = state.recommendedSpots;
    final spotlight = ranked.isNotEmpty ? ranked.first : null;
    final nearby = state.nearby(state.referenceLocation);
    final nearPicks = (nearby.isNotEmpty ? nearby : ranked)
        .take(5)
        .toList();

    final golden = ranked.where(
      (spot) => spot.bestTime?.toLowerCase().contains('golden') ?? false,
    );
    final bestLight = (golden.isNotEmpty ? golden : ranked).take(8).toList();

    return Scaffold(
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Hero(spot: spotlight),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.xl,
                AppSpace.xl,
                AppSpace.xl,
                AppLayout.pageBottomPad,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TodayLightCard(fallbackSpot: spotlight),
                  if (ranked.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: EmptyState(
                        icon: Icons.explore_rounded,
                        title: 'No spots yet',
                        message:
                            'Add the first photo spot and start the map.',
                        actionLabel: 'Add a spot',
                        onAction: () => Navigator.of(context)
                            .push(AppMotion.slideUpModal(const SubmitScreen())),
                      ),
                    )
                  else ...[
                    if (nearPicks.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      SectionTitle(
                        title: 'Near you',
                        actionLabel: 'See map',
                        onAction: () => RootShell.openTab(1),
                      ),
                      for (final spot in nearPicks) ...[
                        SpotRow(
                          spot: spot,
                          heroTag: 'home-near-${spot.id}',
                          distanceKm: state.hasReferenceFix
                              ? state.distanceKm(state.referenceLocation, spot)
                              : null,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                    if (bestLight.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SectionTitle(
                        title: 'Best at golden hour',
                        actionLabel: 'View list',
                        onAction: () => Navigator.of(context).push(
                          AppMotion.slideUp(
                            SpotListScreen(
                              title: 'Golden hour',
                              subtitle:
                                  'Places that earn their best photograph near sunrise or sunset.',
                              spotIds: [for (final spot in bestLight) spot.id],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 208,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          itemCount: bestLight.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, i) => SizedBox(
                            width: 164,
                            child: TopPickCard(
                              spot: bestLight[i],
                              heroTag: 'home-golden-${bestLight[i].id}',
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    SectionTitle(
                      title: 'Topics',
                      actionLabel: 'See all',
                      onAction: () => Navigator.of(context).push(
                        AppMotion.slideUp(const CategoriesScreen()),
                      ),
                    ),
                    _Topics(
                      onTap: (category) => Navigator.of(context).push(
                        AppMotion.slideUp(
                          SpotListScreen(
                            title: category.label,
                            subtitle: category.subtitle,
                            spotIds: [
                              for (final spot in state.categorySpots(category))
                                spot.id,
                            ],
                            emptyMessage:
                                'No ${category.label.toLowerCase()} spots yet. Add the first one.',
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The first screen: one photograph, the app's promise, search, and the best
/// spot right now. Type sits on a scrim so it never depends on how bright the
/// photo is.
class _Hero extends StatelessWidget {
  const _Hero({this.spot});

  final Spot? spot;

  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).height * 0.62).clamp(400.0, 560.0);
    final topInset = MediaQuery.paddingOf(context).top;

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (spot != null)
            SpotImage(photo: spot!.coverPhoto, iconSize: 56)
          else
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1E2A3F), Color(0xFF0B0F17)],
                ),
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x12000000),
                  Color(0xD9000000),
                  Color(0xF20A0D13),
                ],
                stops: [0.0, 0.32, 0.72, 1.0],
              ),
            ),
          ),
          Positioned(
            left: AppSpace.xl,
            right: AppSpace.xl,
            top: topInset + 6,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _greeting(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xCCFFFFFF),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                AppRoundButton(
                  icon: Icons.add_rounded,
                  label: 'Add a spot',
                  onTap: () => Navigator.of(context)
                      .push(AppMotion.slideUpModal(const SubmitScreen())),
                ),
              ],
            ),
          ),
          Positioned(
            left: AppSpace.xl,
            right: AppSpace.xl,
            bottom: AppSpace.xl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Find the light.',
                  style: TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 46,
                    height: 1.02,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.8,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Discover the best spots around you.',
                  style: TextStyle(
                    color: Color(0xD9FFFFFF),
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 18),
                const _SearchPill(),
                if (spot != null) ...[
                  const SizedBox(height: 12),
                  _SpotStrip(spot: spot!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Search photo spots',
      child: PressButton(
        onTap: () =>
            Navigator.of(context).push(AppMotion.slideUp(const SearchScreen())),
        child: GlassPanel(
          tone: GlassTone.subtle,
          form: GlassForm.blur,
          borderRadius: AppRadius.pill,
          blur: 18,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shadows: AppShadows.control,
          child: SizedBox(
            height: 50,
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xE6FFFFFF),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Search nearby...',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 14.5,
                    ),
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

/// The best spot right now, as a short glass strip under the search field.
class _SpotStrip extends StatelessWidget {
  const _SpotStrip({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final metric = context.watch<SettingsState>().metricUnits;
    final distance = state.hasReferenceFix
        ? formatDistance(
            state.distanceKm(state.referenceLocation, spot),
            metric: metric,
          )
        : spot.city;

    return Semantics(
      button: true,
      label: 'Open ${spot.title}',
      child: PressButton(
        onTap: () => openSpot(context, spot, heroTag: 'home-hero-${spot.id}'),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0x66101218),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x26FFFFFF), width: 0.9),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Hero(
                  tag: 'home-hero-${spot.id}',
                  child: SpotImage(photo: spot.coverPhoto, width: 52, height: 52),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spot.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFF5F7FB),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      distance,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xB3FFFFFF),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xCCFFFFFF),
                size: 22,
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// Topic chips. Six, wrapping, each with its own tint.
class _Topics extends StatelessWidget {
  const _Topics({required this.onTap});

  final ValueChanged<SpotCategory> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final category in spotCategories)
          PressButton(
            semanticLabel: 'Open ${category.label} spots',
            onTap: () => onTap(category),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(category.icon, color: category.color, size: 15),
                  const SizedBox(width: 7),
                  Text(
                    category.label,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 5) return 'Good night';
  if (hour < 12) return 'Good morning';
  if (hour < 18) return 'Good afternoon';
  return 'Good evening';
}

/// Kept exported for the design-system test: a plain glass surface used by the
/// hero card, so the material is never hand-rolled twice.
class HomeGlass extends StatelessWidget {
  const HomeGlass({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      tone: GlassTone.subtle,
      form: GlassForm.flat,
      borderRadius: AppRadius.xl,
      padding: const EdgeInsets.all(AppSpace.md),
      shadows: AppShadows.floating,
      child: child,
    );
  }
}
