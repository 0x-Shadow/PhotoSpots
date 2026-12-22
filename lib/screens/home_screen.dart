import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/app_state.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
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
    final height = (MediaQuery.sizeOf(context).height * 0.42).clamp(
      320.0,
      420.0,
    );
    final topInset = MediaQuery.paddingOf(context).top;
    // The headline block and the search/strip column below it must fit the
    // shortest hero even under a tall status inset. Reserve both blocks
    // (77 = display line + gap + sub copy; 130 = search pill + gap + strip)
    // and pull the headline up when they would collide, never above the
    // inset row it shares with the explore button.
    const headlineBlockHeight = 77.0;
    const belowHeadlineHeight = 130.0;
    final fittedTop =
        height -
        headlineBlockHeight -
        AppSpace.md -
        belowHeadlineHeight -
        AppSpace.lg;
    final preferredTop = topInset + 72;
    final headlineTop = (preferredTop < fittedTop ? preferredTop : fittedTop)
        .clamp(topInset + 16, double.infinity);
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
          // Black scrim only, in both modes: the photo stays a photograph
          // and the white copy stays legible over it.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x2E000000),
                  Color(0x00000000),
                  Color(0x52000000),
                ],
                stops: [0, 0.6, 1],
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
            top: headlineTop,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Find the light.',
                    style: AppTypography.display(context)
                        .copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'Discover the best spots around you.',
                    style: AppTypography.body(context)
                        .copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          // The hero ends far above the floating bar now, so the search and
          // spot controls anchored to its bottom edge clear the bar at
          // scroll rest without an inset calculation.
          Positioned(
            left: AppSpace.xl,
            right: AppSpace.xl,
            bottom: AppSpace.lg,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _SearchPill(),
                if (spot != null) ...[
                  const SizedBox(height: AppSpace.md),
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
                  style: AppTypography.label(context)
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The best spot right now, as a glass chip on the hero's bottom edge: the
/// photograph stays visible around it instead of a second opaque card.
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
        child: GlassPanel(
          tone: GlassTone.subtle,
          form: GlassForm.flat,
          borderRadius: AppRadius.card,
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.control),
                child: Hero(
                  tag: 'home-hero-${spot.id}',
                  child: SpotImage(
                    photo: spot.coverPhoto,
                    width: 52,
                    height: 52,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spot.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(context).copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      distance,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption(context)
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: AppSpace.xs),
            ],
          ),
        ),
      ),
    );
  }
}

/// Topic chips. Six, wrapping, monochrome: the category hues stay on the
/// map and category screens, never as competing icon tints here.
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
                  Icon(category.icon, color: AppColors.textSecondary, size: 15),
                  const SizedBox(width: 7),
                  Text(
                    category.label,
                    style: AppTypography.label(context)
                        .copyWith(color: AppColors.textPrimary),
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
