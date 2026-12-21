import 'package:flutter/material.dart';

import '../models/spot.dart';
import '../services/offline_photos.dart';
import '../theme/app_theme.dart';

/// Renders a spot photo from memory (locally submitted) or the network.
class SpotImage extends StatelessWidget {
  const SpotImage({
    super.key,
    required this.photo,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.iconSize = 22,
    this.cacheWidth,
    this.placeholder,
  });

  final SpotPhoto photo;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double iconSize;

  /// Decode width in pixels. Without it a 30px map pin decodes the full
  /// multi-megapixel photo, which is the main cost of a busy map.
  final int? cacheWidth;
  final Widget? placeholder;

  /// Full-screen photos are decoded at a bounded width so a 12-megapixel
  /// upload does not blow the image cache; small thumbnails pass their own
  /// [cacheWidth].
  static const int defaultCacheWidth = 1024;

  @override
  Widget build(BuildContext context) {
    final decodeWidth =
        cacheWidth ??
        (width == null
            ? defaultCacheWidth
            : (width! * MediaQuery.devicePixelRatioOf(context)).round());
    final placeholder =
        this.placeholder ??
        Image.asset(
          'assets/images/spot_placeholder.jpg',
          fit: fit,
          width: width,
          height: height,
          cacheWidth: decodeWidth,
          errorBuilder: (_, _, _) => Container(
            width: width,
            height: height,
            color: AppColors.surfaceElevated,
            child: Icon(
              Icons.landscape_rounded,
              color: AppColors.textFaint,
              size: iconSize,
            ),
          ),
        );

    final bytes = photo.bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        width: width,
        height: height,
        cacheWidth: decodeWidth,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    final offline = OfflinePhotos.fileFor(photo.url);
    if (offline != null) {
      return Image.file(
        offline,
        fit: fit,
        width: width,
        height: height,
        cacheWidth: decodeWidth,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    return Image.network(
      photo.url,
      fit: fit,
      width: width,
      height: height,
      cacheWidth: decodeWidth,
      gaplessPlayback: true,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        if (this.placeholder != null) return placeholder;
        return SizedBox(
          width: width,
          height: height,
          child: ColoredBox(
            color: AppColors.surfaceElevated,
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.textFaint,
                ),
              ),
            ),
          ),
        );
      },
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
