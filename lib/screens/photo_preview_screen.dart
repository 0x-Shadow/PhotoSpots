import 'package:flutter/material.dart';

import '../models/spot.dart';
import '../services/offline_photos.dart';
import '../services/photo_format.dart';
import '../theme/app_theme.dart';
import '../widgets/photo_360_viewer.dart';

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

  /// Photos the person chose to view as a sphere, for files whose metadata
  /// was stripped before they reached the app.
  final Set<int> _forced360 = {};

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

  void _goToPage(int index) {
    if (index < 0 || index >= widget.photos.length) return;
    _controller.jumpToPage(index);
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            // A 360 photo owns horizontal drags to look around; the page
            // cannot also claim them, or the sphere appears to ignore touch.
            physics: _is360 ? const NeverScrollableScrollPhysics() : null,
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) {
              final photo = widget.photos[i];
              if (photo.is360 || _forced360.contains(i)) {
                return Photo360Viewer(
                  image: OfflinePhotos.provider(photo),
                  width: MediaQuery.sizeOf(context).width,
                  height: MediaQuery.sizeOf(context).height,
                  showHint: false,
                );
              }
              return _PhotoRegular(image: OfflinePhotos.provider(photo));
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
                  if (!_is360 && _canOffer360)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _PreviewPressButton(
                        semanticLabel: 'View as a 360 photo',
                        onTap: () => setState(() => _forced360.add(_index)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x99000000),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0x33FFFFFF)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.threesixty_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'View as 360',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_is360)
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
          if (_is360 && widget.photos.length > 1)
            SafeArea(
              child: Align(
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _PageArrow(
                      icon: Icons.chevron_left_rounded,
                      label: 'Previous photo',
                      onTap: _index > 0 ? () => _goToPage(_index - 1) : null,
                    ),
                    _PageArrow(
                      icon: Icons.chevron_right_rounded,
                      label: 'Next photo',
                      onTap: _index + 1 < widget.photos.length
                          ? () => _goToPage(_index + 1)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          // Bottom hint: what the gesture does on this photo.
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
                  child: Text(
                    _is360
                        ? 'Drag to look around · pinch to zoom · double-tap to reset'
                        : 'Pinch to zoom · tap to close',
                    style: const TextStyle(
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

  bool get _is360 => widget.photos[_index].is360 || _forced360.contains(_index);

  /// True when this photo is not tagged 360 but has the 2:1 shape of a
  /// spherical capture, so the viewer can offer the switch instead of
  /// silently showing a flattened panorama.
  bool get _canOffer360 {
    final photo = widget.photos[_index];
    if (photo.is360) return false;
    // Older uploads may have lost their projection metadata. Let viewers
    // explicitly try the sphere for remote photos as well.
    if (photo.bytes == null) return true;
    return PhotoFormat.looksEquirectangular(photo.bytes!);
  }
}

class _PageArrow extends StatelessWidget {
  const _PageArrow({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    icon: Icon(icon),
    color: Colors.white,
    style: IconButton.styleFrom(backgroundColor: Colors.black54),
  );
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
      child: GestureDetector(onTap: onTap, child: child),
    );
  }
}
