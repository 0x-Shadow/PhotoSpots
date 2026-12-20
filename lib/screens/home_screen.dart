import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/app_state.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/categories.dart';
import '../utils/format.dart';
import '../utils/light_state.dart';
import '../utils/navigation.dart';
import '../widgets/glass.dart';
import '../widgets/light_card.dart';
import '../widgets/place_card.dart';
import '../widgets/spot_image.dart';
import '../widgets/state_views.dart';
import 'categories_screen.dart';
import 'root_shell.dart';
import 'search_screen.dart';
import 'spot_list_screen.dart';
import 'submit_screen.dart';

/// Home: today's light, the spot of the day, the light rail, topics and
/// what is near. No full-bleed hero photo — the light card is the hero.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ranked = state.recommendedSpots;
    final spotlight = ranked.isNotEmpty ? ranked.first : null;
    final spotOfDay = _spotOfDay(ranked);

    final golden = ranked.where(
      (spot) => spot.bestTime?.toLowerCase().contains('golden') ?? false,
    );
    final bestLight = (golden.isNotEmpty ? golden : ranked)
        .where((spot) => spot.id != spotOfDay?.id)
        .take(8)
        .toList();

    final nearby = state.nearby(state.referenceLocation);
    final nearPicks = (nearby.isNotEmpty ? nearby : ranked)
        .where((spot) => spot.id != spotOfDay?.id)
        .take(8)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Header(greeting: _greeting(), live: state.realtimeConnected),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.xl,
                AppSpace.lg,
                AppSpace.xl,
                AppLayout.pageBottomPad,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TodayLightCard(fallbackSpot: spotlight),
                  if (spotOfDay == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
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
                    const SizedBox(height: 26),
                    _SpotOfDayCard(spot: spotOfDay),
                    if (bestLight.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      _SectionHeader(
                        icon: Icons.wb_sunny_rounded,
                        iconColor: AppColors.star,
                        title: 'Best at golden hour',
                        actionLabel: 'See map',
                        onAction: () => RootShell.openTab(1),
                      ),
                      const SizedBox(height: 12),
                      _Rail(spots: bestLight, tagPrefix: 'golden'),
                    ],
                    const SizedBox(height: 28),
                    _SectionHeader(
                      icon: Icons.layers_rounded,
                      iconColor: AppColors.textSecondary,
                      title: 'Topics',
                      actionLabel: 'See all',
                      onAction: () => Navigator.of(context)
                          .push(AppMotion.slideUp(const CategoriesScreen())),
                    ),
                    const SizedBox(height: 12),
                    _CategoriesGrid(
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
                    if (nearPicks.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      _SectionHeader(
                        icon: Icons.near_me_rounded,
                        iconColor: AppColors.accent,
                        title: state.hasUserLocation
                            ? 'Near you'
                            : 'Community favorites',
                        actionLabel: 'See all',
                        onAction: () => Navigator.of(context).push(
                          AppMotion.slideUp(
                            SpotListScreen(
                              title: state.hasUserLocation
                                  ? 'Near you'
                                  : 'Community favorites',
                              subtitle: state.hasUserLocation
                                  ? 'Closest photo spots to your current location.'
                                  : 'The most saved and liked spots right now.',
                              spotIds: [for (final spot in nearPicks) spot.id],
                              sort: state.hasUserLocation
                                  ? SpotListSort.nearest
                                  : SpotListSort.popular,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _Rail(spots: nearPicks, tagPrefix: 'near'),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One spot per day, stable for the whole day and different tomorrow.
  Spot? _spotOfDay(List<Spot> ranked) {
    if (ranked.isEmpty) return null;
    final now = DateTime.now();
    final dayOfYear = now
            .difference(DateTime(now.year, 1, 1))
            .inDays;
    return ranked[dayOfYear % ranked.length];
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }
}

/// Header: greeting, live state, the promise, and the search pill.
class _Header extends StatelessWidget {
  const _Header({required this.greeting, this.live = false});

  final String greeting;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpace.xl,
        topInset + 14,
        AppSpace.xl,
        6,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF1E9DC), AppColors.background],
          stops: [0.0, 0.92],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.place_rounded,
                color: AppColors.textSecondary,
                size: 15,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  greeting,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              if (live)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 6,
                        height: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Live',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Find the light.',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 38,
              height: 1.02,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Photo spots, the right hour, and the weather to go with it.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          PressButton(
            semanticLabel: 'Search photo spots',
            onTap: () => Navigator.of(context)
                .push(AppMotion.slideUp(const SearchScreen())),
            child: GlassPanel(
              form: GlassForm.flat,
              tone: GlassTone.strong,
              borderRadius: AppRadius.pill,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shadows: AppShadows.control,
              child: const SizedBox(
                height: 50,
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search spots, cities or light',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The spot of the day: one photo, one reason to leave the house.
class _SpotOfDayCard extends StatelessWidget {
  const _SpotOfDayCard({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final metric = context.watch<SettingsState>().metricUnits;
    final state = context.watch<AppState>();
    final phase = LightEngine.now(
      latitude: spot.location.latitude,
      longitude: spot.location.longitude,
    );
    final distance = state.hasReferenceFix
        ? formatDistance(
            state.distanceKm(state.referenceLocation, spot),
            metric: metric,
          )
        : spot.city;

    return Semantics(
      button: true,
      label: 'Spot of the day: ${spot.title}',
      child: PressButton(
        onTap: () => openSpot(context, spot, heroTag: 'spot-of-day'),
        child: Container(
          height: 268,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            boxShadow: AppShadows.card,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'spot-of-day',
                child: SpotImage(photo: spot.coverPhoto, iconSize: 42),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xD9000000)],
                    stops: [0.35, 1.0],
                  ),
                ),
              ),
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    boxShadow: AppShadows.control,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: AppColors.accent,
                        size: 13,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Spot of the day',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spot.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        height: 1.12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.wb_sunny_rounded,
                          color: AppColors.star,
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${phase.phaseLabel} now · ${spot.bestTime ?? 'any light'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFE7E3DC),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.place_rounded,
                          color: Color(0xFFE7E3DC),
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            distance,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFE7E3DC),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A horizontal photo rail. One card size everywhere, so rails never jump.
class _Rail extends StatelessWidget {
  const _Rail({required this.spots, required this.tagPrefix});

  final List<Spot> spots;
  final String tagPrefix;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: spots.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => RevealItem(
          index: i,
          total: spots.length,
          child: SizedBox(
            width: 172,
            child: TopPickCard(
              spot: spots[i],
              heroTag: '$tagPrefix-$i-${spots[i].id}',
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.onAction,
    required this.actionLabel,
    this.icon,
    this.iconColor = AppColors.textSecondary,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;
  final IconData? icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: '$actionLabel $title',
          child: PressButton(
            onTap: onAction,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.only(left: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel,
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.accent,
                    size: 14,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Two columns of quiet topic tiles.
class _CategoriesGrid extends StatelessWidget {
  const _CategoriesGrid({required this.onTap});

  final ValueChanged<SpotCategory> onTap;

  @override
  Widget build(BuildContext context) {
    final categories = spotCategories.take(4).toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 620 ? 4 : 2;
        final spacing = 10.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (var i = 0; i < categories.length; i++)
              SizedBox(
                width: width,
                child: RevealItem(
                  index: i,
                  total: categories.length,
                  child: SizedBox(
                    height: 86,
                    child: _CategoryCard(
                      category: categories[i],
                      onTap: () => onTap(categories[i]),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onTap});

  final SpotCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${category.label} — ${category.subtitle}',
      child: PressButton(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                category.color.withValues(alpha: 0.12),
                AppColors.surface,
              ],
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(category.icon, color: category.color, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        category.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textFaint,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
