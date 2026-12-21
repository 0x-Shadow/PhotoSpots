import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/ranking.dart';
import '../widgets/spot_row.dart';
import '../widgets/state_views.dart';
import '../widgets/ui_kit.dart';
import 'search_screen.dart';
import '../theme/app_animations.dart';

enum SpotListSort { popular, newest, nearest }

/// A real feed of spots — used by category tiles and every "See all" link.
class SpotListScreen extends StatefulWidget {
  const SpotListScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.spotIds,
    this.emptyMessage = 'No spots in this collection yet.',
    this.sort = SpotListSort.popular,
    this.showRanking = true,
  });

  final String title;
  final String subtitle;
  final List<String> spotIds;
  final String emptyMessage;
  final SpotListSort sort;
  final bool showRanking;

  @override
  State<SpotListScreen> createState() => _SpotListScreenState();
}

class _SpotListScreenState extends State<SpotListScreen> {
  late SpotListSort _sort = widget.sort;

  List<Spot> _resolve(AppState state) {
    final byId = {for (final spot in state.spots) spot.id: spot};
    final spots = [
      for (final id in widget.spotIds)
        if (byId[id] != null) byId[id]!,
    ];

    switch (_sort) {
      case SpotListSort.popular:
        final profile = state.interestProfile;
        return SpotRanking.recommend(spots, profile);
      case SpotListSort.newest:
        spots.sort((a, b) {
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
      case SpotListSort.nearest:
        final origin = state.referenceLocation;
        spots.sort(
          (a, b) => state
              .distanceKm(origin, a)
              .compareTo(state.distanceKm(origin, b)),
        );
    }
    return spots;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final spots = _resolve(state);

    return Scaffold(
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.lg,
              AppSpace.xl,
              AppLayout.pageBottomPad,
            ),
            children: [
              ScreenTitle(
                title: widget.title,
                subtitle: widget.subtitle,
                onBack: () => Navigator.of(context).maybePop(),
                trailing: AppRoundButton(
                  icon: Icons.search_rounded,
                  label: 'Search spots',
                  onTap: () => Navigator.of(
                    context,
                  ).push(AppMotion.slideUp(const SearchScreen())),
                ),
              ),
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _SortBar(
                  sort: _sort,
                  onChanged: (value) => setState(() => _sort = value),
                ),
              ),
              const SizedBox(height: 16),
              if (spots.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: EmptyState(
                    icon: Icons.photo_camera_outlined,
                    title: 'Nothing here yet',
                    message: widget.emptyMessage,
                  ),
                )
              else
                for (final spot in spots) ...[
                  SpotRow(
                    spot: spot,
                    heroTag: 'list-${widget.title}-${spot.id}',
                    distanceKm: state.hasReferenceFix
                        ? state.distanceKm(state.referenceLocation, spot)
                        : null,
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.sort, required this.onChanged});

  final SpotListSort sort;
  final ValueChanged<SpotListSort> onChanged;

  static const labels = {
    SpotListSort.popular: 'Popular',
    SpotListSort.newest: 'Newest',
    SpotListSort.nearest: 'Nearest',
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final value in SpotListSort.values) ...[
          PressButton(
            semanticLabel: 'Sort by ${labels[value]}',
            onTap: () => onChanged(value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              height: AppLayout.minTapTarget,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: value == sort ? AppColors.accent : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: value == sort ? AppColors.accent : AppColors.hairline,
                ),
              ),
              child: Text(
                labels[value]!,
                style: TextStyle(
                  color: value == sort
                      ? AppColors.onAction
                      : AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ],
    );
  }
}
