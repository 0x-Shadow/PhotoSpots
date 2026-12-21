import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/app_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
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
                    onAdd: () => Navigator.of(
                      context,
                    ).push(AppMotion.slideUpModal(const SubmitScreen())),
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
                        subtitle:
                            'The community favorites, ranked by saves and likes.',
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

class _EmptySaved extends StatelessWidget {
  const _EmptySaved({required this.onAdd, required this.onExplore});

  final VoidCallback onAdd;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppRoundButton(
          icon: Icons.add_rounded,
          label: 'Add a spot',
          onTap: onAdd,
          size: 72,
          iconSize: 30,
        ),
        const SizedBox(height: 22),
        Text(
          'No saved spots yet',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Save your favorite places to see them here.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.5,
            height: 1.4,
          ),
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
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 15),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sort == _items[i].value
                    ? AppColors.accent
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: sort == _items[i].value
                      ? AppColors.accent
                      : AppColors.hairline,
                ),
              ),
              child: Text(
                _items[i].label,
                style: TextStyle(
                  color: sort == _items[i].value
                      ? AppColors.onAction
                      : AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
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
    return SpotRow(
      spot: spot,
      heroTag: heroTag,
      distanceKm: distanceKm,
    );
  }
}
