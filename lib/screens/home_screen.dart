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
    final nearPicks = (nearby.isNotEmpty ? nearby : ranked).take(5).toList();

    final golden = ranked.where(
      (spot) => spot.bestTime?.toLowerCase().contains('golden') ?? false,
    );
    final bestLight = (golden.isNotEmpty ? golden : ranked).take(8).toList();

    return Scaffold(
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Hero(spot: spotlight),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.xl,
                AppSpace.xl,
                AppSpace.xl,
                AppLayout.navBarHeight + AppLayout.navBarLift + AppSpace.xl,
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
                        message: 'Add the first photo spot and start the map.',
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
                              subtitle: 'Places that earn their best photograph near sunrise or sunset.',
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
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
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
                      onAction: () => Navigator.of(context)
                          .push(AppMotion.slideUp(const CategoriesScreen())),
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
    final height = MediaQuery.sizeOf(context).height.clamp(520.0, 900.0);
    final topInset = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (spot != null)
            SpotImage(
              photo: spot!.coverPhoto,
              iconSize: 56,
              placeholder: const Image(
                image: AssetImage('assets/images/home_hero.jpg'),
                fit: BoxFit.cover,
                alignment: Alignment(0.65, 0),
              ),
            )
          else
            const Image(
              image: AssetImage('assets/images/home_hero.jpg'),
              fit: BoxFit.cover,
              alignment: Alignment(0.65, 0),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.background.withValues(alpha: 0.95),
                  AppColors.background.withValues(alpha: 0.70),
                  AppColors.background.withValues(alpha: 0.14),
                  AppColors.background.withValues(alpha: 0.92),
                ],
                stops: const [0, 0.22, 0.59, 1],
              ),
            ),
          ),
          Positioned(
            top: topInset + 16,
            right: AppSpace.xl,
            child: AppRoundButton(
              icon: Icons.near_me_rounded,
              label: 'Explore map',
              onTap: () => RootShell.openTab(1),
            ),
          ),
          Positioned(
            left: AppSpace.xl,
            top: topInset + 72,
            child: SizedBox(
              width: 220,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Find the light.',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 46,
                      height: 1.02,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Discover the best spots around you.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: AppSpace.xl,
            right: AppSpace.xl,
            bottom:
                106 +
                (MediaQuery.paddingOf(context).bottom -
                        AppLayout.navBarHeight -
                        AppLayout.navBarAddLift -
                        AppLayout.navBarLift)
                    .clamp(0.0, double.infinity),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _SearchPill(),
                if (spot != null) ...[
                  const SizedBox(height: 14),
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
    // Both appearances use the same surface over the photograph.
    return Semantics(
      button: true,
      label: 'Search photo spots',
      child: PressButton(
        onTap: () =>
            Navigator.of(context).push(AppMotion.slideUp(const SearchScreen())),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            color: AppColors.surface.withValues(alpha: 0.94),
            border: Border.all(color: AppColors.glassBorder, width: 0.8),
          ),
          child: Row(
            children: [
              Icon(
                Icons.search_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Search nearby...',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14.5,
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
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.glassBorder, width: 0.9),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Hero(
                  tag: 'home-hero-${spot.id}',
                  child: SpotImage(
                    photo: spot.coverPhoto,
                    width: 52,
                    height: 52,
                  ),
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
                      style: TextStyle(
                        color: AppColors.textPrimary,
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
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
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
