import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// A real spherical viewer for equirectangular 360° photos (DJI, Insta360,
/// GoPro Max and friends).
///
/// The image is mapped onto the inside of a sphere: drag to look around in
/// both directions, pinch to zoom, double-tap to recentre. It renders with a
/// small warped mesh, so it needs no 3D engine and stays sharp on any screen.
class Photo360Viewer extends StatefulWidget {
  const Photo360Viewer({
    super.key,
    required this.image,
    this.width,
    this.height,
    this.onReset,
    this.onTap,
    this.showHint = true,
    this.autoSpin = false,
  });

  final ImageProvider image;
  final double? width;
  final double? height;
  final VoidCallback? onReset;
  final VoidCallback? onTap;

  /// Shows the `360° · drag to look around` pill.
  final bool showHint;

  /// Slow idle rotation, for a hero preview.
  final bool autoSpin;

  @override
  State<Photo360Viewer> createState() => _Photo360ViewerState();
}

class _Photo360ViewerState extends State<Photo360Viewer> {
  static const _minFov = 30.0;
  static const _maxFov = 100.0;

  ui.Image? _image;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  Object? _error;

  /// Degrees. Zero looks at the centre of the equirectangular strip.
  double _yaw = 0;
  double _pitch = 0;
  double _fov = 72;
  double _dragStartFov = 72;

  Offset? _lastFocal;
  bool _dragging = false;

  Timer? _spinTimer;

  @override
  void initState() {
    super.initState();
    _resolve();
    _startSpinIfNeeded();
  }

  @override
  void didUpdateWidget(covariant Photo360Viewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _releaseStream();
      _image?.dispose();
      _image = null;
      _error = null;
      _resolve();
    }
    if (oldWidget.autoSpin != widget.autoSpin) {
      _startSpinIfNeeded();
    }
  }

  void _startSpinIfNeeded() {
    _spinTimer?.cancel();
    _spinTimer = null;
    if (!widget.autoSpin) return;
    _spinTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!mounted || _dragging || !_isVisible) return;
      setState(() => _yaw = (_yaw + 0.12) % 360);
    });
  }

  /// Idle spin must not burn frames on a screen the user cannot see.
  bool get _isVisible {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    return TickerMode.valuesOf(context).enabled;
  }

  void _resolve() {
    // Bound decoded memory for large camera exports while retaining detail
    // when looking through the sphere.
    final stream = ResizeImage(
      widget.image,
      width: 4096,
    ).resolve(ImageConfiguration.empty);
    _stream = stream;
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted) {
          info.dispose();
          return;
        }
        setState(() {
          _image?.dispose();
          _image = info.image.clone();
          _error = null;
        });
        info.dispose();
      },
      onError: (error, _) {
        if (!mounted) return;
        setState(() => _error = error);
      },
    );
    _listener = listener;
    stream.addListener(listener);
  }

  void _releaseStream() {
    final stream = _stream;
    final listener = _listener;
    if (stream != null && listener != null) stream.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _spinTimer?.cancel();
    _releaseStream();
    _image?.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _yaw = 0;
      _pitch = 0;
      _fov = 72;
    });
    widget.onReset?.call();
  }

  @override
  Widget build(BuildContext context) {
    final size = _viewerSize(context);
    final image = _image;

    return SizedBox(
      width: size.width,
      height: size.height,
      child: ClipRect(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _lastFocal = details.focalPoint;
            _dragStartFov = _fov;
            setState(() => _dragging = true);
          },
          onScaleUpdate: (details) {
            final focal = details.focalPoint;
            final last = _lastFocal;
            if (last != null) {
              final delta = focal - last;
              // One full screen width sweeps the whole 360°, scaled by how
              // zoomed in we are so zoomed-in drags stay precise.
              final degPerPx = _fov / 90.0;
              setState(() {
                _yaw = (_yaw - delta.dx * degPerPx) % 360;
                _pitch = (_pitch + delta.dy * degPerPx).clamp(-85.0, 85.0);
              });
            }
            _lastFocal = focal;
            if (details.scale != 1.0) {
              setState(() {
                _fov = (_dragStartFov / details.scale).clamp(_minFov, _maxFov);
              });
            }
          },
          onScaleEnd: (_) {
            _lastFocal = null;
            setState(() => _dragging = false);
          },
          onDoubleTap: _reset,
          onTap: widget.onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF0B0B0C)),
              if (image != null)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _SpherePainter(
                      image: image,
                      yawDeg: _yaw,
                      pitchDeg: _pitch,
                      fovDeg: _fov,
                    ),
                  ),
                )
              else if (_error != null)
                Center(
                  child: Text(
                    'This 360° photo could not be opened.',
                    style: AppTypography.label(context)
                        .copyWith(color: Colors.white70),
                  ),
                )
              else
                const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white70,
                    ),
                  ),
                ),
              if (image != null)
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ViewerControl(
                        icon: Icons.center_focus_strong_rounded,
                        label: 'Reset view',
                        onTap: _reset,
                      ),
                      const SizedBox(height: 6),
                      _ViewerControl(
                        icon: Icons.add_rounded,
                        label: 'Zoom in',
                        onTap: () => setState(
                          () => _fov = (_fov - 8).clamp(_minFov, _maxFov),
                        ),
                      ),
                      const SizedBox(height: 6),
                      _ViewerControl(
                        icon: Icons.remove_rounded,
                        label: 'Zoom out',
                        onTap: () => setState(
                          () => _fov = (_fov + 8).clamp(_minFov, _maxFov),
                        ),
                      ),
                    ],
                  ),
                ),
              if (image != null && widget.showHint && !_dragging)
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x99000000),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '360° · drag to look · pinch to zoom',
                      style: AppTypography.caption(context).copyWith(
                        color: Colors.white,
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
  }

  Size _viewerSize(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final overrideW = widget.width;
    final overrideH = widget.height;
    if (overrideW != null && overrideH != null) {
      return Size(overrideW, overrideH);
    }
    final width = overrideW ?? screen.width;
    var height = overrideH ?? (width * 0.75);
    final maxHeight = screen.height * 0.78;
    if (height > maxHeight) height = maxHeight;
    return Size(width, height);
  }
}

/// Warps the equirectangular photo onto the visible slice of the sphere.
class _SpherePainter extends CustomPainter {
  _SpherePainter({
    required this.image,
    required this.yawDeg,
    required this.pitchDeg,
    required this.fovDeg,
  });

  final ui.Image image;
  final double yawDeg;
  final double pitchDeg;
  final double fovDeg;

  static const _cols = 36;
  static const _rows = 18;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final width = size.width;
    final height = size.height;

    final yaw = yawDeg * math.pi / 180;
    final pitch = pitchDeg * math.pi / 180;
    final halfFov = fovDeg * math.pi / 180 / 2;
    final tanHalf = math.tan(halfFov);
    final aspect = width / height;
    final cosYaw = math.cos(yaw);
    final sinYaw = math.sin(yaw);
    final cosPitch = math.cos(pitch);
    final sinPitch = math.sin(pitch);

    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();

    final positions = <Offset>[];
    final texCoords = <Offset>[];

    for (var row = 0; row <= _rows; row++) {
      // Screen y from top to bottom.
      final sy = (row / _rows) * 2 - 1;
      for (var col = 0; col <= _cols; col++) {
        final sx = (col / _cols) * 2 - 1;
        positions.add(Offset((sx + 1) * 0.5 * width, (sy + 1) * 0.5 * height));

        // Ray in camera space: +z forward, +y up.
        final x = sx * aspect * tanHalf;
        final y = -sy * tanHalf;
        const z = 1.0;

        // Yaw around the vertical axis.
        final x1 = x * cosYaw + z * sinYaw;
        final z1 = -x * sinYaw + z * cosYaw;
        final y1 = y;

        // Pitch around the horizontal axis (positive looks up).
        final y2 = y1 * cosPitch - z1 * sinPitch;
        final z2 = y1 * sinPitch + z1 * cosPitch;
        final x2 = x1;

        final len = math.sqrt(x2 * x2 + y2 * y2 + z2 * z2);
        final elevation = math.asin((y2 / len).clamp(-1.0, 1.0));
        final azimuth = math.atan2(x2, z2);

        // Longitude 0 sits at yaw 0; texture wraps in x across the full 360°.
        var u = (azimuth / (2 * math.pi) + 0.5) * imgW;
        final v = (0.5 - elevation / math.pi).clamp(0.0, 1.0) * imgH;

        // Keep texture u continuous across the seam for this quad row.
        if (col > 0) {
          final prevU = texCoords[texCoords.length - 1].dx;
          while (u - prevU > imgW / 2) {
            u -= imgW;
          }
          while (prevU - u > imgW / 2) {
            u += imgW;
          }
        }
        texCoords.add(Offset(u, v));
      }
    }

    final indices = <int>[];
    final stride = _cols + 1;
    for (var row = 0; row < _rows; row++) {
      for (var col = 0; col < _cols; col++) {
        final a = row * stride + col;
        final b = a + 1;
        final c = a + stride;
        final d = c + 1;
        indices
          ..add(a)
          ..add(c)
          ..add(b)
          ..add(b)
          ..add(c)
          ..add(d);
      }
    }

    final vertices = ui.Vertices(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texCoords,
      indices: indices,
    );

    final matrix = Matrix4.identity().storage;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true
      ..shader = ui.ImageShader(
        image,
        TileMode.repeated,
        TileMode.clamp,
        matrix,
      );

    canvas.drawVertices(vertices, BlendMode.srcOver, paint);
  }

  @override
  bool shouldRepaint(covariant _SpherePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.yawDeg != yawDeg ||
      oldDelegate.pitchDeg != pitchDeg ||
      oldDelegate.fovDeg != fovDeg;
}

/// One small round control over the sphere. Drawn on the photo, never on the
/// ground, so it uses white on a dark scrim instead of a palette token.
class _ViewerControl extends StatelessWidget {
  const _ViewerControl({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x8C000000),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}
