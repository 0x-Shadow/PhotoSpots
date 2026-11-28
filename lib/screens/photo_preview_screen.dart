import 'package:flutter/material.dart';

import '../models/spot.dart';
import '../theme/app_theme.dart';

/// Full-screen photo viewer for spot gallery photos.
///
/// Regular photos show with pinch-to-zoom; spherical 360° captures (DJI Mini
/// 4K, Insta360, DJI 360) show a drag-to-look-around viewer. Opens as a modal
/// route so gestures never conflict with the page view behind it.
class PhotoPreviewScreen extends StatefulWidget {
  const PhotoPreviewScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  final List<SpotPhoto> photos;
  final int initialIndex;

  @override
  State<PhotoPreviewScreen> createState() => _PhotoPreviewScreenState();
}

class _PhotoPreviewScreenState extends State<PhotoPreviewScreen> {
  late PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) {
              final photo = widget.photos[i];
              if (photo.is360) {
                return _Photo360Full(
                  image: photo.bytes != null
                      ? MemoryImage(photo.bytes!)
                      : NetworkImage(photo.url),
                );
              }
              return _PhotoRegular(
                image: photo.bytes != null
                    ? MemoryImage(photo.bytes!)
                    : NetworkImage(photo.url),
              );
            },
          ),
          // Header: close + counter + 360 hint.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _PreviewPressButton(
                    semanticLabel: 'Close preview',
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.hairline),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_index + 1} of ${widget.photos.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (widget.photos[_index].is360)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.star.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_camera_rounded,
                            color: Colors.white,
                            size: 12,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '360° · drag to look around',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Bottom hint: tap to close, drag on 360.
          if (!_is360)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Pinch to zoom · tap to close',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool get _is360 => widget.photos[_index].is360;
}

/// Regular photo with pinch-to-zoom.
class _PhotoRegular extends StatelessWidget {
  const _PhotoRegular({required this.image});

  final ImageProvider image;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      boundaryMargin: const EdgeInsets.all(100),
      minScale: 0.5,
      maxScale: 3.0,
      child: Center(
        child: Image(image: image, fit: BoxFit.contain),
      ),
    );
  }
}

/// Full-screen 360° viewer with drag-to-look-around.
class _Photo360Full extends StatefulWidget {
  const _Photo360Full({required this.image});

  final ImageProvider image;

  @override
  State<_Photo360Full> createState() => _Photo360FullState();
}

class _Photo360FullState extends State<_Photo360Full> {
  double _pan = 0.0;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Fill screen, keep equirectangular 2:1 proportion.
    final width = size.width;
    var height = size.width / 2;
    final maxHeight = size.height * 0.85;
    if (height > maxHeight) height = maxHeight;
    final verticalOffset = (size.height - height) / 2;

    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        setState(() {
          _pan += details.delta.dx;
          if (width > 0 && _pan >= width) _pan -= width;
          if (_pan < 0) _pan = 0;
        });
      },
      onDoubleTap: () => setState(() => _pan = 0.0),
      child: Container(
        color: Colors.black,
        child: Stack(
          children: [
            Positioned(
              top: verticalOffset,
              left: -_pan,
              width: width * 2,
              height: height,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _image(width, height),
                  _image(width, height),
                ],
              ),
            ),
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Drag to look around · double-tap to reset',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _image(double width, double height) {
    return SizedBox(
      width: width,
      height: height,
      child: Image(
        image: widget.image,
        fit: BoxFit.cover,
        width: width,
        height: height,
      ),
    );
  }
}

class _PreviewPressButton extends StatelessWidget {
  const _PreviewPressButton({
    required this.semanticLabel,
    required this.onTap,
    required this.child,
  });

  final String semanticLabel;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        child: child,
      ),
    );
  }
}
