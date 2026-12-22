import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../map/map_tile_layers.dart';
import '../map/tile_sources.dart';
import '../screens/root_shell.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// A small, non-interactive map showing where a spot is. Tapping it opens the
/// full Map tab centred on the pin.
class SpotMiniMap extends StatefulWidget {
  const SpotMiniMap({
    super.key,
    required this.point,
    required this.label,
    this.height = 120,
    this.probe,
  });

  final LatLng point;
  final String label;
  final double height;

  /// Injectable for tests; production uses the shared tile probe.
  final Future<TileProbeResult> Function(MapStyle)? probe;

  @override
  State<SpotMiniMap> createState() => _SpotMiniMapState();
}

class _SpotMiniMapState extends State<SpotMiniMap> {
  bool _streetFallback = false;
  bool _failed = false;

  /// Bumped on retry so the tile layers probe the basemap again.
  int _attempt = 0;

  void _onFallback(String _) {
    if (_streetFallback) {
      if (!_failed) setState(() => _failed = true);
      return;
    }
    setState(() => _streetFallback = true);
  }

  void _retry() {
    setState(() {
      _streetFallback = false;
      _failed = false;
      _attempt++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final preferred = context.watch<SettingsState>().activeMapStyle;
    final style = _streetFallback ? TileSources.street : preferred;

    return Semantics(
      button: true,
      label: widget.label,
      child: PressButton(
        semanticLabel: widget.label,
        onTap: () {
          RootShell.openMapAt(widget.point);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AbsorbPointer(
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: widget.point,
                        initialZoom: 15,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.none,
                        ),
                      ),
                      children: [
                        MapTileLayers(
                          key: ValueKey(_attempt),
                          style: style,
                          onFallback: _onFallback,
                          probe: widget.probe,
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: widget.point,
                              width: 32,
                              height: 32,
                              child: Icon(
                                Icons.place_rounded,
                                color: AppColors.accent,
                                size: 30,
                              ),
                            ),
                          ],
                        ),
                        MapAttribution(style: style),
                      ],
                    ),
                  ),
                ),
                if (_failed)
                  Positioned.fill(
                    child: Container(
                      color: AppColors.background.withValues(alpha: 0.92),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Map unavailable',
                            style: AppTypography.caption(context),
                          ),
                          TextButton(
                            onPressed: _retry,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
