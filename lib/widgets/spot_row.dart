import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../state/settings_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/navigation.dart';
import '../widgets/spot_image.dart';
import '../widgets/ui_kit.dart';

/// One spot as a row: image, name, distance and rating, chevron.
///
/// Saved, All Spots, Home and Profile all use this row, so a place looks the
/// same everywhere it appears.
class SpotRow extends StatelessWidget {
  const SpotRow({
    super.key,
    required this.spot,
    this.distanceKm,
    this.heroTag,
    this.trailing,
    this.onTap,
  });

  final Spot spot;
  final double? distanceKm;
  final String? heroTag;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metric = context.watch<SettingsState>().metricUnits;

    return Semantics(
      button: true,
      label: 'Open ${spot.title}',
      child: AppCard(
        padding: const EdgeInsets.all(9),
        radius: AppRadius.lg,
        onTap:
            onTap ?? () => openSpot(context, spot, heroTag: heroTag),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: heroTag == null
                  ? SpotImage(photo: spot.coverPhoto, width: 68, height: 68)
                  : Hero(
                      tag: heroTag!,
                      child: SpotImage(
                        photo: spot.coverPhoto,
                        width: 68,
                        height: 68,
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
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.place_rounded,
                        color: AppColors.textSecondary,
                        size: 13,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          distanceKm != null
                              ? formatDistance(distanceKm!, metric: metric)
                              : spot.city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      if (distanceKm != null) ...[
                        const SizedBox(width: 10),
                        Icon(
                          Icons.star_rounded,
                          color: AppColors.star,
                          size: 13,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          spot.rating.toStringAsFixed(1),
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            trailing ??
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textFaint,
                  size: 22,
                ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
