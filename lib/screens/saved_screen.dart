import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/app_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/actions.dart';
import '../utils/format.dart';
import '../widgets/spot_row.dart';
import '../widgets/ui_kit.dart';
import 'root_shell.dart';
import 'submit_screen.dart';
import 'spot_list_screen.dart';

enum _SavedSort { recent, alphabetical, nearest }

/// Saved: a plain list of the places the person kept. Title, sort, rows. No
/// grid, no counts shouted in the corner.
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  _SavedSort _sort = _SavedSort.recent;

  List<Spot> _sorted(List<Spot> saved, AppState state) {
    final list = [...saved];
    switch (_sort) {
      case _SavedSort.recent:
        break;
      case _SavedSort.alphabetical:
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case _SavedSort.nearest:
        final origin = state.referenceLocation;
        list.sort(
          (a, b) => state
              .distanceKm(origin, a)
              .compareTo(state.distanceKm(origin, b)),
        );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final saved = _sorted(state.savedSpots, state);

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
                title: 'Saved',
                subtitle: 'Your favorite spots.',
                trailing: AppRoundButton(
                  icon: Icons.more_horiz_rounded,
                  label: 'Saved options',
                  onTap: () => _showOptions(context, state),
                ),
              ),
              const SizedBox(height: 20),
              if (saved.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: _EmptySaved(
                    onAdd: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUpModal(const SubmitScreen())),
                    onExplore: () => RootShell.openTab(1),
                  ),
                )
              else ...[
                _SortBar(
                  sort: _sort,
                  onChanged: (value) => setState(() => _sort = value),
                ),
                const SizedBox(height: 16),
                for (final spot in saved) ...[
                  SpotRow(
                    spot: spot,
                    heroTag: 'saved-${spot.id}',
                    distanceKm: state.hasReferenceFix
                        ? state.distanceKm(state.referenceLocation, spot)
                        : null,
                    trailing: IconButton(
                      onPressed: () => toggleSaveWithFeedback(context, spot),
                      tooltip: 'Remove from saved',
                      constraints: const BoxConstraints(
                        minWidth: AppLayout.minTapTarget,
                        minHeight: AppLayout.minTapTarget,
                      ),
                      icon: Icon(
                        Icons.bookmark_rounded,
                        color: AppColors.accent,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (saved.length < 3) ...[
                  const SizedBox(height: 6),
                  _FindMoreCard(onTap: () => RootShell.openTab(1)),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showOptions(BuildContext context, AppState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        void pick(_SavedSort sort) {
          Navigator.of(sheetContext).pop();
          setState(() => _sort = sort);
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MenuRow(
                icon: Icons.schedule_rounded,
                label: 'Most recent first',
                onTap: () => pick(_SavedSort.recent),
              ),
              MenuRow(
                icon: Icons.sort_by_alpha_rounded,
                label: 'A to Z',
                onTap: () => pick(_SavedSort.alphabetical),
              ),
              MenuRow(
                icon: Icons.near_me_rounded,
                label: 'Nearest first',
                onTap: () => pick(_SavedSort.nearest),
              ),
              MenuRow(
                icon: Icons.explore_rounded,
                label: 'Find more spots',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    AppMotion.slideUp(
                      SpotListScreen(
                        title: 'Find spots',
                        subtitle: 'The community favorites, ranked by saves and likes.',
                        spotIds: [
                          for (final spot in state.recommendedSpots) spot.id,
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

/// Shown when the list holds one or two places — enough to feel started, not
/// enough to stop exploring. A quiet card, never a call to action in the empty
/// state, which has its own map prompt.
class _FindMoreCard extends StatelessWidget {
  const _FindMoreCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.md,
        ),
        child: Row(
          children: [
            Icon(
              Icons.explore_outlined,
              color: AppColors.textSecondary,
              size: 22,
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Find more spots',
                    style: AppTypography.title(context).copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Browse the map for your next place.',
                    style: AppTypography.caption(context).copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
          ],
        ),
      ),
    );
  }
}

class _EmptySaved extends StatelessWidget {
  const _EmptySaved({required this.onAdd, required this.onExplore});

  final VoidCallback onAdd;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppRoundButton(
          icon: Icons.bookmark_outline_rounded,
          label: 'Explore map',
          onTap: onExplore,
          size: 72,
          iconSize: 30,
        ),
        const SizedBox(height: 22),
        Text(
          'No saved spots yet',
          textAlign: TextAlign.center,
          style: AppTypography.title(context).copyWith(color: AppColors.textPrimary),
        ),
        const SizedBox(height: 8),
        Text(
          'Save your favorite places to see them here.',
          textAlign: TextAlign.center,
          style: AppTypography.label(context).copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 22),
        AppPill(
          label: 'Explore map',
          onTap: onExplore,
          tone: AppPillTone.glass,
          height: 50,
        ),
      ],
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.sort, required this.onChanged});

  final _SavedSort sort;
  final ValueChanged<_SavedSort> onChanged;

  static const _items = <({_SavedSort value, String label})>[
    (value: _SavedSort.recent, label: 'Recent'),
    (value: _SavedSort.alphabetical, label: 'A to Z'),
    (value: _SavedSort.nearest, label: 'Nearest'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          PressButton(
            semanticLabel: 'Sort saved by ${_items[i].label}',
            onTap: () => onChanged(_items[i].value),
            child: Container(
              height: AppLayout.minTapTarget,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: AppChipStyle.decoration(
                selected: sort == _items[i].value,
              ),
              child: Text(
                _items[i].label,
                style: AppTypography.label(context).copyWith(
                  color: AppChipStyle.foreground(
                    selected: sort == _items[i].value,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Kept for the map's saved-sheet and older call sites.
class SavedSpotCard extends StatelessWidget {
  const SavedSpotCard({
    super.key,
    required this.spot,
    required this.heroTag,
    this.distanceKm,
  });

  final Spot spot;
  final String heroTag;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    return SpotRow(spot: spot, heroTag: heroTag, distanceKm: distanceKm);
  }
}
