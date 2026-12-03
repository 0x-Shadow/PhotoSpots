import 'package:flutter/material.dart';

import '../models/spot.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';

/// Full-screen, swipeable photo viewer.
///
/// Normal photos get pinch/double-tap zoom. Photos flagged as panoramas open in
/// a wrapped 360° look-around mode instead of a flat, letterboxed strip.
class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
    this.heroTag,
  });

  final List<SpotPhoto> photos;
  final int initialIndex;
  final String? heroTag;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex.clamp(
      0,
      widget.photos.isEmpty ? 0 : widget.photos.length - 1,
    ),
  );
  late int _index = _controller.initialPage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) {
              final photo = photos[i];
              final page = _PhotoPage(
                photo: photo,
                heroTag: i == widget.initialIndex ? widget.heroTag : null,
              );
              return page;
            },
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    _RoundIconButton(
                      tooltip: 'Close photo',
                      icon: Icons.close_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    if (photos.length > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x8A000000),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${_index + 1}/${photos.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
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

class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.photo, this.heroTag});

  final SpotPhoto photo;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final image = _PhotoImage(photo: photo);
    final content = photo.isPanorama
        ? Stack(
            fit: StackFit.expand,
            children: [
              _WrapPanoramaViewer(child: image),
              Positioned(
                left: 0,
                right: 0,
                bottom: 32,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x8A000000),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x33FFFFFF)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.threesixty_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        SizedBox(width: 6),
                        Text(
                          '360° · drag to look around',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          )
        : _ZoomablePhoto(photo: photo);

    if (heroTag == null) return content;
    return Hero(tag: heroTag!, child: content);
  }
}

class _PhotoImage extends StatelessWidget {
  const _PhotoImage({required this.photo});

  final SpotPhoto photo;

  @override
  Widget build(BuildContext context) {
    final bytes = photo.bytes;
    final placeholder = const ColoredBox(
      color: AppColors.surfaceElevated,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: AppColors.textFaint,
          size: 40,
        ),
      ),
    );
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => placeholder,
      );
    }
    return Image.network(
      photo.url,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

/// Pinch/double-tap zoom for regular photos.
class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({required this.photo});

  final SpotPhoto photo;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _transformation = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final zoomedIn = _transformation.value.getMaxScaleOnAxis() > 1.05;
    if (zoomedIn) {
      _transformation.value = Matrix4.identity();
      return;
    }
    final position = _doubleTapDetails?.localPosition;
    final size = context.size;
    if (position == null || size == null) return;
    const scale = 2.0;
    _transformation.value = Matrix4.identity()
      ..translateByDouble(
        -position.dx * (scale - 1),
        -position.dy * (scale - 1),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, scale, 1);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transformation,
        minScale: 1,
        maxScale: 5,
        child: SizedBox.expand(
          child: _PhotoImage(photo: widget.photo),
        ),
      ),
    );
  }
}

/// Dependency-free 360° look-around: the equirectangular image is repeated
/// horizontally so a drag wraps around instead of hitting an edge.
class _WrapPanoramaViewer extends StatefulWidget {
  const _WrapPanoramaViewer({required this.child});

  final Widget child;

  @override
  State<_WrapPanoramaViewer> createState() => _WrapPanoramaViewerState();
}

class _WrapPanoramaViewerState extends State<_WrapPanoramaViewer> {
  double _scale = 1;
  double _scaleAtStart = 1;
  double _offsetX = 0;
  double _offsetY = 0;
  Offset _lastFocal = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final viewportHeight = constraints.maxHeight;
        // Two viewport widths of content is a walkable slice of a 2:1 pano.
        final tileWidth = viewportWidth * 2 * _scale;
        final tileHeight = viewportHeight * _scale;
        final maxY = tileHeight - viewportHeight;
        final y = _offsetY.clamp(-maxY, 0.0);
        final x = _offsetX % tileWidth;

        Widget tile() => SizedBox(
              width: tileWidth,
              height: tileHeight,
              child: widget.child,
            );

        return ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (details) {
              _scaleAtStart = _scale;
              _lastFocal = details.focalPoint;
            },
            onScaleUpdate: (details) {
              setState(() {
                _scale = (_scaleAtStart * details.scale).clamp(1.0, 4.0);
                final delta = details.focalPoint - _lastFocal;
                _lastFocal = details.focalPoint;
                _offsetX -= delta.dx;
                _offsetY += delta.dy;
              });
            },
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(left: -x, top: y, child: tile()),
                Positioned(left: -x + tileWidth, top: y, child: tile()),
                Positioned(left: -x - tileWidth, top: y, child: tile()),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: PressButton(
        semanticLabel: tooltip,
        onTap: onTap,
        child: Container(
          width: AppLayout.minTapTarget,
          height: AppLayout.minTapTarget,
          decoration: BoxDecoration(
            color: const Color(0x8A000000),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

/// Fade-in for the viewer chrome so it feels like a photo surface, not a page.
class PhotoViewerRoute extends PageRouteBuilder<void> {
  PhotoViewerRoute({required Widget child})
      : super(
          opaque: true,
          barrierColor: Colors.black,
          transitionDuration: AppMotion.quick,
          reverseTransitionDuration: AppMotion.quick,
          pageBuilder: (_, _, _) => child,
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        );
}

/// Convenience for callers that hold a spot's gallery.
void openPhotoViewer(
  BuildContext context, {
  required List<SpotPhoto> photos,
  required int initialIndex,
  String? heroTag,
}) {
  if (photos.isEmpty) return;
  Navigator.of(context).push(
    PhotoViewerRoute(
      child: PhotoViewerScreen(
        photos: photos,
        initialIndex: initialIndex,
        heroTag: heroTag,
      ),
    ),
  );
}
