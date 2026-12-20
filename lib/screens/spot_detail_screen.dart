import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../services/photo_compression.dart';
import '../state/app_state.dart';
import '../state/auth_state.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/actions.dart';
import '../utils/categories.dart';
import '../utils/format.dart';
import '../utils/light_state.dart';
import '../utils/share.dart';
import '../utils/solar.dart';
import '../widgets/comments_section.dart';
import '../widgets/edit_spot_sheet.dart';
import '../widgets/glass.dart';
import '../widgets/moderation_dialogs.dart';
import '../widgets/photo_360_viewer.dart';
import '../widgets/spot_image.dart';
import '../widgets/sun_path.dart';
import 'photo_preview_screen.dart';
import '../widgets/spot_mini_map.dart';
import '../widgets/state_views.dart';
import 'author_profile_screen.dart';
import 'spot_list_screen.dart';

/// Spot detail: hero, honest facts, a location preview and one reachable
/// action bar. All type comes from the theme; sections are divided by space
/// and hairlines rather than nested cards.
class SpotDetailScreen extends StatefulWidget {
  const SpotDetailScreen({super.key, required this.spotId, this.heroTag});

  final String spotId;
  final String? heroTag;

  @override
  State<SpotDetailScreen> createState() => _SpotDetailScreenState();
}

class _SpotDetailScreenState extends State<SpotDetailScreen> {
  final _pageController = PageController();
  int _photoIndex = 0;
  bool _scrolled = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final settings = context.watch<SettingsState>();
    final spot = state.spotById(widget.spotId);

    if (spot == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Spot not found',
                  message: 'It may have been removed from the map.',
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Go back'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final saved = state.isSaved(spot.id);
    final hasFix = state.hasReferenceFix;
    final photos = spot.galleryPhotos;
    final photoIndex = _photoIndex >= photos.length ? 0 : _photoIndex;

    return Scaffold(
      body: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.depth != 0 ||
                  notification.metrics.axis != Axis.vertical) {
                return false;
              }
              final scrolled = notification.metrics.pixels > 180;
              if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
              return false;
            },
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppSpace.section),
              child: ResponsiveBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HeroGallery(
                      spot: spot,
                      photos: photos,
                      controller: _pageController,
                      index: photoIndex,
                      heroTag: widget.heroTag,
                      onPageChanged: (i) => setState(() => _photoIndex = i),
                      onPhotoTap: (i) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PhotoPreviewScreen(
                              photos: photos,
                              initialIndex: i,
                            ),
                          ),
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            spot.title,
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(fontSize: 27, letterSpacing: -0.9),
                          ),
                          const SizedBox(height: 9),
                          _RatingRow(
                            spot: spot,
                            hasFix: hasFix,
                            distanceLabel: hasFix
                                ? formatDistance(
                                    state.distanceKm(
                                      state.referenceLocation,
                                      spot,
                                    ),
                                    metric: settings.metricUnits,
                                  )
                                : 'demo area',
                          ),
                          const SizedBox(height: 12),
                          _EngagementRow(spot: spot),
                          const SizedBox(height: 18),
                          SpotMiniMap(
                            point: spot.location,
                            label: 'Open ${spot.title} on the map',
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              _FactTile(
                                icon: Icons.wb_sunny_outlined,
                                title: 'Best time',
                                value: spot.bestTime ?? 'Anytime',
                                color: AppColors.catSunset,
                              ),
                              const SizedBox(width: 9),
                              _FactTile(
                                icon: Icons.category_rounded,
                                title: 'Category',
                                value: categoryForSpot(spot).label,
                                color: AppColors.catPhoto,
                              ),
                              const SizedBox(width: 9),
                              _FactTile(
                                icon: Icons.bookmark_outline_rounded,
                                title: 'Saves',
                                value: formatCount(spot.saveCount),
                                color: AppColors.accent,
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _SolarLightCard(spot: spot),
                          const SizedBox(height: 20),
                          Text(
                            spot.description,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          if (spot.focalLength != null ||
                              spot.tripodFriendly == true ||
                              (spot.accessNote?.isNotEmpty ?? false)) ...[
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (spot.focalLength != null)
                                  _GearChip(
                                    icon: Icons.camera_alt_outlined,
                                    label: spot.focalLength!,
                                  ),
                                if (spot.tripodFriendly == true)
                                  const _GearChip(
                                    icon: Icons.straighten_rounded,
                                    label: 'Tripod friendly',
                                  ),
                                if (spot.accessNote != null &&
                                    spot.accessNote!.isNotEmpty)
                                  _GearChip(
                                    icon: Icons.directions_walk_rounded,
                                    label: spot.accessNote!,
                                  ),
                              ],
                            ),
                          ],
                          if (spot.city.isNotEmpty ||
                              (spot.submittedBy?.isNotEmpty ?? false)) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                if (spot.city.isNotEmpty) ...[
                                  const Icon(
                                    Icons.place_rounded,
                                    color: AppColors.textFaint,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      spot.city,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ),
                                ],
                                if (spot.city.isNotEmpty &&
                                    (spot.submittedBy?.isNotEmpty ?? false))
                                  const Text(
                                    ' · ',
                                    style: TextStyle(
                                      color: AppColors.textFaint,
                                    ),
                                  ),
                                if (spot.submittedBy != null &&
                                    spot.submittedBy!.isNotEmpty)
                                  Flexible(
                                    child: InkWell(
                                      onTap: () => Navigator.of(context).push(
                                        AppMotion.slideUp(
                                          AuthorProfileScreen(
                                            authorName: spot.submittedBy!,
                                            authorId: spot.submittedById,
                                          ),
                                        ),
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 2,
                                          horizontal: 2,
                                        ),
                                        child: Text(
                                          'Shared by ${spot.submittedBy}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.accent,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (spot.tags.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final tag in spot.tags)
                                  InkWell(
                                    onTap: () => Navigator.of(context).push(
                                      AppMotion.slideUp(
                                        SpotListScreen(
                                          title: '#$tag',
                                          subtitle: 'Every spot tagged $tag.',
                                          spotIds: [
                                            for (final item in state.spots)
                                              if (item.tags.any(
                                                (t) =>
                                                    t.toLowerCase() ==
                                                    tag.toLowerCase(),
                                              ))
                                                item.id,
                                          ],
                                          emptyMessage: 'No other spots use this tag yet.',
                                        ),
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 44,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceElevated,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: AppColors.hairline,
                                        ),
                                      ),
                                      child: Text(
                                        '#$tag',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 26),
                          const Divider(height: 1, color: AppColors.hairline),
                          const SizedBox(height: 22),
                          _CommunityPhotos(
                            spot: spot,
                            photos: photos,
                            index: photoIndex,
                            onSelect: (i) {
                              setState(() => _photoIndex = i);
                              _pageController.animateToPage(
                                i,
                                duration: AppMotion.quick,
                                curve: AppMotion.easeOut,
                              );
                            },
                          ),
                          const SizedBox(height: 26),
                          CommentsSection(spotId: spot.id),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _StickyBar(scrolled: _scrolled, spot: spot),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _ActionBar(spot: spot, saved: saved),
          ),
        ],
      ),
    );
  }
}

/// Back and Share stay reachable after the hero leaves the viewport.
class _StickyBar extends StatelessWidget {
  const _StickyBar({required this.scrolled, required this.spot});

  final bool scrolled;
  final Spot spot;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        key: const ValueKey('sticky_bar'),
        opacity: scrolled ? 1 : 0,
        duration: AppMotion.instant,
        child: IgnorePointer(
          ignoring: !scrolled,
          // Full-bleed top bar: no radius, and the rim comes from the
          // material's glassBorder rather than a hairline of its own.
          child: GlassPanel(
            form: GlassForm.blur,
            tone: GlassTone.strong,
            borderRadius: 0,
            blur: 24,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    PressButton(
                      semanticLabel: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.textPrimary,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        spot.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    PressButton(
                      semanticLabel: 'Share this spot',
                      onTap: () => shareLocationLink(
                        context,
                        lat: spot.location.latitude,
                        lng: spot.location.longitude,
                        title: spot.title,
                      ),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.ios_share_rounded,
                          color: AppColors.textPrimary,
                          size: 21,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({
    required this.spot,
    required this.hasFix,
    required this.distanceLabel,
  });

  final Spot spot;
  final bool hasFix;
  final String distanceLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    // Ratings only exist once real people leave them; never show a made-up
    // number with a zero review count.
    final hasReviews = spot.reviewCount > 0;
    return Row(
      children: [
        const Icon(Icons.star_rounded, color: AppColors.star, size: 18),
        const SizedBox(width: 4),
        if (hasReviews) ...[
          Text(
            spot.rating.toStringAsFixed(1),
            style: theme.titleSmall?.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '(${formatCount(spot.reviewCount)} reviews)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.bodySmall,
            ),
          ),
        ] else
          Flexible(
            child: Text(
              'No reviews yet',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.bodySmall,
            ),
          ),
        const Spacer(),
        Icon(
          Icons.near_me_rounded,
          color: hasFix ? AppColors.textSecondary : AppColors.textFaint,
          size: 15,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            hasFix ? distanceLabel : 'Near the demo city',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _HeroGallery extends StatelessWidget {
  const _HeroGallery({
    required this.spot,
    required this.photos,
    required this.controller,
    required this.index,
    required this.heroTag,
    required this.onPageChanged,
    required this.onPhotoTap,
  });

  final Spot spot;
  final List<SpotPhoto> photos;
  final PageController controller;
  final int index;
  final String? heroTag;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPhotoTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      child: SizedBox(
        height: 380,
        child: Stack(
          children: [
            PageView.builder(
              controller: controller,
              itemCount: photos.length,
              onPageChanged: onPageChanged,
              itemBuilder: (_, i) {
                final photo = photos[i];
                final Widget image = photo.is360
                    ? Photo360Viewer(
                        image: photo.bytes != null
                            ? MemoryImage(photo.bytes!)
                            : NetworkImage(photo.url),
                        width: MediaQuery.sizeOf(context).width,
                        height: 380,
                        autoSpin: photo.bytes == null,
                      )
                    : SpotImage(photo: photo, iconSize: 48);
                Widget child;
                if (i == 0 && heroTag != null) {
                  child = Hero(tag: heroTag!, child: image);
                } else {
                  child = image;
                }
                return GestureDetector(
                  onTap: () => onPhotoTap(i),
                  child: child,
                );
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 130,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.55),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    PressButton(
                      semanticLabel: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.hairline),
                        ),
                        child: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                      ),
                    ),
                    const Spacer(),
                    PressButton(
                      semanticLabel: 'Share this spot',
                      onTap: () => shareLocationLink(
                        context,
                        lat: spot.location.latitude,
                        lng: spot.location.longitude,
                        title: spot.title,
                      ),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.hairline),
                        ),
                        child: const Icon(
                          Icons.ios_share_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SpotMoreButton(spot: spot),
                  ],
                ),
              ),
            ),
            if (photos.length > 1)
              Positioned(
                bottom: 14,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${index + 1} / ${photos.length}',
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Honest engagement: saves, likes, comments and views are real numbers from
/// the store, so "famous" is measurable rather than decorative.
class _EngagementRow extends StatelessWidget {
  const _EngagementRow({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final live = context.watch<AppState>().realtimeConnected;
    final items = <(IconData, String, Color)>[
      (
        Icons.bookmark_rounded,
        '${formatCount(spot.saveCount)} saves',
        AppColors.star,
      ),
      (
        Icons.favorite_rounded,
        '${formatCount(spot.likeCount)} likes',
        AppColors.like,
      ),
      (
        Icons.forum_rounded,
        '${formatCount(spot.commentCount)} comments',
        AppColors.accent,
      ),
      (
        Icons.visibility_rounded,
        '${formatCount(spot.viewCount)} views',
        AppColors.textSecondary,
      ),
    ];

    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final (icon, label, color) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        if (live)
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 5,
                height: 5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              SizedBox(width: 5),
              Text(
                'Live',
                style: TextStyle(
                  color: AppColors.success,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 9),
            Text(title, textAlign: TextAlign.center, style: theme.bodySmall),
            const SizedBox(height: 2),
            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.titleSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotMoreButton extends StatelessWidget {
  const _SpotMoreButton({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final auth = context.read<AuthState>();
    final isOwner =
        auth.activeUserId != null &&
        (spot.submittedById == auth.activeUserId ||
            (auth.isLocalOnlyMode && spot.submittedById == 'you'));

    return Semantics(
      button: true,
      label: 'More options',
      child: PopupMenuButton<String>(
        tooltip: 'More options',
        color: AppColors.surfaceElevated,
        onSelected: (value) async {
          if (value == 'edit') {
            final saved = await showEditSpotSheet(context, spot);
            if (saved && context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Spot updated.')));
            }
          } else if (value == 'report') {
            await showReportSheet(
              context,
              targetType: 'spot',
              targetId: spot.id,
              authorId: spot.submittedById,
              authorName: spot.submittedBy,
            );
          }
          if (value == 'appeal') {
            final ok = await app.appealHiddenSpot(spot.id);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  ok
                      ? 'Appeal filed. The hidden content will be reviewed.'
                      : 'No appeal available for this content.',
                ),
              ),
            );
          } else if (value == 'block' && spot.submittedById != null) {
            await app.blockUser(spot.submittedById!);
            if (!context.mounted) return;
            Navigator.of(context).maybePop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('User blocked and spots hidden.')),
            );
          } else if (value == 'delete') {
            if (!context.mounted) return;
            final confirm = await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Delete spot?'),
                content: const Text(
                  'This removes your spot and its photos from the map.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
            if (confirm == true && context.mounted) {
              try {
                await app.deleteSpot(spot);
                if (!context.mounted) return;
                Navigator.of(context).maybePop();
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Spot deleted.')));
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not delete spot.')),
                );
              }
            }
          }
        },
        itemBuilder: (_) => [
          if (isOwner) ...[
            if (spot.isHidden)
              const PopupMenuItem(value: 'appeal', child: Text('Appeal hide')),
            const PopupMenuItem(value: 'edit', child: Text('Edit spot')),
            const PopupMenuItem(
              value: 'delete',
              child: Text(
                'Delete spot',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ],
          if (!isOwner) ...[
            const PopupMenuItem(value: 'report', child: Text('Report spot')),
            if (spot.submittedById != null &&
                spot.submittedById!.isNotEmpty &&
                spot.submittedById != 'photospot-seed')
              const PopupMenuItem(value: 'block', child: Text('Block author')),
          ],
        ],
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.hairline),
          ),
          child: const Icon(
            Icons.more_horiz_rounded,
            color: AppColors.textPrimary,
            size: 20,
          ),
        ),
      ),
    );
  }
}

class _SolarLightCard extends StatelessWidget {
  const _SolarLightCard({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final light = SolarCalculator.forLocation(
      latitude: spot.location.latitude,
      longitude: spot.location.longitude,
      date: DateTime.now(),
    );

    if (light.isPolarDay || light.isPolarNight) {
      return const SizedBox.shrink();
    }

    final now = LightEngine.now(
      latitude: spot.location.latitude,
      longitude: spot.location.longitude,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: now.phase == LightPhase.goldenHour
                      ? AppColors.star.withValues(alpha: 0.18)
                      : AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  now.phaseLabel,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              SunPathDial(
                latitude: spot.location.latitude,
                longitude: spot.location.longitude,
                size: 88,
              ),
            ],
          ),
          Text(
            now.nextChange == null
                ? now.nextLabel
                : '${now.nextLabel} in ${now.untilLabel}',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            now.advice,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.hairline),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: _SolarCell(
                  label: 'Sunrise',
                  value: SolarCalculator.formatTime(light.sunrise),
                ),
              ),
              Expanded(
                child: _SolarCell(
                  label: 'Golden',
                  value: SolarCalculator.formatTime(light.eveningGoldenStart),
                  accent: AppColors.star,
                ),
              ),
              Expanded(
                child: _SolarCell(
                  label: 'Sunset',
                  value: SolarCalculator.formatTime(light.sunset),
                ),
              ),
              Expanded(
                child: _SolarCell(
                  label: 'Blue hr',
                  value: SolarCalculator.formatTime(light.eveningBlueEnd),
                  accent: AppColors.accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SolarCell extends StatelessWidget {
  const _SolarCell({required this.label, required this.value, this.accent});

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textFaint,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: accent ?? AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _GearChip extends StatelessWidget {
  const _GearChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// The community gallery for a spot: every angle people have shared, plus a
/// one-tap way for anyone to add their own. Several photos can be contributed
/// in one pass — useful when a place deserves more than a single frame.
class _CommunityPhotos extends StatefulWidget {
  const _CommunityPhotos({
    required this.spot,
    required this.photos,
    required this.index,
    required this.onSelect,
  });

  final Spot spot;
  final List<SpotPhoto> photos;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  State<_CommunityPhotos> createState() => _CommunityPhotosState();
}

class _CommunityPhotosState extends State<_CommunityPhotos> {
  bool _uploading = false;

  Future<void> _addPhotos() async {
    if (_uploading) return;
    if (!await requireSignedInAccount(
      context,
      actionLabel: 'add photos to spots',
    )) {
      return;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final app = context.read<AppState>();
    try {
      final picked = await ImagePicker().pickMultiImage(
        requestFullMetadata: true,
      );
      if (picked.isEmpty || !mounted) return;
      setState(() => _uploading = true);
      var added = 0;
      for (final file in picked) {
        final raw = await file.readAsBytes();
        final sanitized = await compressForUpload(raw);
        await app.addSpotPhoto(spotId: widget.spot.id, photoBytes: sanitized);
        added++;
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            added == 1
                ? 'Your photo was added to this spot.'
                : '$added photos were added to this spot.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not add photos: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final photos = widget.photos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.photo_library_outlined,
              color: AppColors.textSecondary,
              size: 18,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Community photos',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.titleMedium?.copyWith(fontSize: 17),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${photos.length}',
              style: const TextStyle(
                color: AppColors.textFaint,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: _uploading ? null : _addPhotos,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: _uploading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: photos.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 9),
            itemBuilder: (_, i) {
              if (i == photos.length) {
                return PressButton(
                  semanticLabel: 'Add your photos to this spot',
                  onTap: () {
                    if (!_uploading) _addPhotos();
                  },
                  child: Container(
                    width: 92,
                    decoration: BoxDecoration(
                      color: AppColors.glassFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.glassBorder),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          color: AppColors.textPrimary,
                          size: 24,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add yours',
                          style: theme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final selected = i == widget.index;
              return GestureDetector(
                onTap: () => widget.onSelect(i),
                child: AnimatedContainer(
                  duration: AppMotion.quick,
                  width: 138,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? AppColors.textPrimary
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SpotImage(photo: photos[i], cacheWidth: 300),
                        if (photos[i].uploadedBy != null)
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x99000000),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                photos[i].uploadedBy!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.spot, required this.saved});

  final Spot spot;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final state = context.watch<AppState>();
    final liked = state.isLiked(spot.id);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassPanel(
        borderRadius: 26,
        blur: 28,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        // The shared floating shadow, not a bespoke one: the bar is the same
        // material as every other glass surface and should lift the same way.
        child: ResponsiveBody(
          child: Row(
            children: [
              Semantics(
                button: true,
                label: liked ? 'Unlike this spot' : 'Like this spot',
                child: PressButton(
                  onTap: () => toggleLikeWithFeedback(context, spot),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: liked
                          ? AppColors.like.withValues(alpha: 0.18)
                          : const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: liked
                            ? AppColors.like.withValues(alpha: 0.5)
                            : AppColors.hairline,
                      ),
                    ),
                    child: Icon(
                      liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: liked ? AppColors.like : AppColors.textPrimary,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: saved ? 'Remove from saved' : 'Save spot',
                child: PressButton(
                  onTap: () => toggleSaveWithFeedback(context, spot),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    child: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_outline_rounded,
                      color: saved ? AppColors.star : AppColors.textPrimary,
                      size: 23,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: 'Share this spot',
                child: PressButton(
                  onTap: () => shareLocationLink(
                    context,
                    lat: spot.location.latitude,
                    lng: spot.location.longitude,
                    title: spot.title,
                  ),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    child: const Icon(
                      Icons.ios_share_rounded,
                      color: AppColors.textPrimary,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: PressButton(
                  semanticLabel: 'Get directions to ${spot.title}',
                  onTap: () => openDirections(context, spot),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.action,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.navigation_rounded,
                          color: AppColors.onAction,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Get Directions',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.labelLarge?.copyWith(
                              color: AppColors.onAction,
                              fontWeight: FontWeight.w800,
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
        ),
      ),
    );
  }
}
