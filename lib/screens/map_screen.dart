import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/spot.dart';
import '../map/map_tile_layers.dart';
import '../map/tile_sources.dart';
import '../state/app_state.dart';
import '../state/location_outcome.dart';
import '../widgets/location_prompt.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/actions.dart';
import '../utils/categories.dart';
import '../utils/format.dart';
import '../utils/navigation.dart';
import '../utils/ranking.dart';
import '../utils/share.dart';
import '../widgets/map_pin.dart';
import '../widgets/spot_image.dart';

enum _MapSort { recommended, nearest, topRated, saved }

/// Map screen — category pins, filters, sorting, and a floating spot card.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  /// A point requested by another screen (e.g. a spot's mini-map). The map
  /// consumes it on the next frame and clears it, so it never re-centres twice.
  static final ValueNotifier<LatLng?> focusRequest = ValueNotifier<LatLng?>(null);

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _mapController = MapController();
  final _searchController = TextEditingController();

  /// Typing filters the whole catalog, so coalesce keystrokes instead of
  /// re-filtering + re-ranking on every character.
  Timer? _searchDebounce;

  String? _selectedId;

  /// Category id from [spotFilters]; null means every category.
  String? _filterCategoryId;
  String _query = '';
  _MapSort _sort = _MapSort.recommended;
  bool _sortInitialized = false;
  bool _mapReady = false;
  LatLng? _lastCenteredLocation;
  DateTime? _lastMarkerTap;

  /// Marker culling & throttling. Rebuilding pins on every pinch-zoom frame
  /// causes lag when zooming in and out, so camera updates are coalesced via
  /// [_cameraThrottle] and settled cleanly when the gesture ends.
  LatLngBounds? _bufferedBounds;
  double _zoom = 12.5;
  bool _showPhotoPins = true;
  Timer? _cameraThrottle;
  MapCamera? _latestCamera;
  LatLng? _lastGeoFetchCenter;

  /// Memoized filtered+sorted list so pan/zoom frames never recompute Haversine
  /// distances over the entire catalog.
  String? _memoFilter;
  String? _memoQuery;
  _MapSort? _memoSort;
  LatLng? _memoOrigin;
  bool? _memoPersonalize;
  List<Spot> _memoResult = const [];
  int? _memoVersion;

  /// Bumped whenever [_visible] actually recomputes. Local setState changes
  /// (filter chip, debounced query, sort sheet) do not notify AppState, so
  /// `spotsVersion` alone cannot invalidate the marker list.
  int _visibleRevision = 0;

  /// Camera frames must not rebuild `Marker`s: a fresh list makes
  /// `MarkerLayer.didUpdateWidget` drop its projected-key cache and re-sort
  /// hundreds of pins. The key below changes only on a meaningful state change.
  List<Marker>? _memoMarkers;
  String? _memoMarkersKey;

  /// At most this many pins render an image; the rest stay cheap glyph pins.
  static const int _photoPinCap = 60;

  /// The basemap actually rendered: the preferred style unless the probe
  /// found it unusable and the session fell back.
  MapStyle _activeStyle = TileSources.dark;
  String? _preferredUrl;
  String? _fallbackNotice;
  bool _tilesFailed = false;
  LatLng? _pendingFocus;
  final _tilesKey = GlobalKey<MapTileLayersState>();

  @override
  void initState() {
    super.initState();
    MapScreen.focusRequest.addListener(_onFocusRequested);
    final requested = MapScreen.focusRequest.value;
    if (requested != null) {
      MapScreen.focusRequest.value = null;
      _pendingFocus = requested;
    }
  }

  void _onFocusRequested() {
    final point = MapScreen.focusRequest.value;
    if (point == null) return;
    MapScreen.focusRequest.value = null;
    setState(() {
      _pendingFocus = point;
      _selectedId = null;
      _filterCategoryId = null;
      _query = '';
    });
    _moveMap(point, 15);
  }

  /// Re-reads the preferred style when Settings changes it, so a style picked
  /// there takes over and any session fallback is dropped.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = context.watch<SettingsState>();
    if (!_sortInitialized && settings.loaded) {
      _sortInitialized = true;
      _sort = switch (settings.defaultMapSort) {
        'nearest' => _MapSort.nearest,
        'top_rated' => _MapSort.topRated,
        'saved' => _MapSort.saved,
        _ => _MapSort.recommended,
      };
    }
    final preferred = settings.activeMapStyle;
    if (_preferredUrl == null || preferred.urlTemplate != _preferredUrl) {
      _preferredUrl = preferred.urlTemplate;
      _activeStyle = preferred;
      _fallbackNotice = null;
      _tilesFailed = false;
    }
  }

  /// The probe could not use the active style: either fall back to the street
  /// style or, when that has already failed too, show the failure panel.
  void _onFallback(String styleId) {
    final settings = context.read<SettingsState>();
    setState(() {
      if (styleId == _activeStyle.id || settings.mapStyle == styleId) {
        _tilesFailed = true;
        return;
      }
      _activeStyle = TileSources.byId(styleId, cartoApiKey: settings.cartoApiKey);
      _fallbackNotice = 'Basemap unavailable — using OpenStreetMap.';
      _tilesFailed = false;
    });
  }

  /// Re-probes the preferred style from scratch.
  void _retryTiles() {
    final settings = context.read<SettingsState>();
    setState(() {
      _activeStyle = settings.activeMapStyle;
      _preferredUrl = _activeStyle.urlTemplate;
      _fallbackNotice = null;
      _tilesFailed = false;
    });
    _tilesKey.currentState?.retry();
  }

  /// Moves the camera only once the map has been laid out, so an early tap or
  /// a location fix that arrives during startup cannot throw.
  void _moveMap(LatLng point, double zoom) {
    if (!_mapReady) return;
    try {
      _mapController.move(point, zoom);
    } catch (_) {
      // The controller is not attached yet; the next fix will center it.
    }
  }

  /// Centers on the first real location fix, but never fights the user's
  /// panning afterwards.
  void _centerOnUserOnce(AppState state) {
    if (!_mapReady || !state.hasUserLocation) return;
    final location = state.referenceLocation;
    if (_lastCenteredLocation == location) return;
    _lastCenteredLocation = location;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _moveMap(location, 13.5);
    });
  }

  /// The selected spot, but only while it is visible under the active filter
  /// and search query.
  /// Coalesces camera updates so pinch-zooming in/out never triggers 60fps
  /// marker rebuilds. Culling & zoom-level thresholds update at most ~7 times
  /// per second while moving, plus immediately once the gesture finishes.
  void _onCameraChanged(MapCamera camera) {
    if (!_mapReady) return;
    _latestCamera = camera;
    if (_cameraThrottle?.isActive ?? false) return;
    _cameraThrottle = Timer(const Duration(milliseconds: 140), () {
      if (mounted && _latestCamera != null) {
        _applyCameraState(_latestCamera!);
      }
    });
  }

  void _onMapEvent(MapEvent event) {
    if (!_mapReady) return;
    if (event is MapEventMoveEnd ||
        event is MapEventFlingAnimationEnd ||
        event is MapEventDoubleTapZoomEnd) {
      _cameraThrottle?.cancel();
      _applyCameraState(event.camera);
      _maybeFetchNearby(event.camera.center);
    }
  }

  void _maybeFetchNearby(LatLng center) {
    const distance = Distance();
    final prev = _lastGeoFetchCenter;
    if (prev != null &&
        distance.as(LengthUnit.Kilometer, prev, center) < 25) {
      return;
    }
    _lastGeoFetchCenter = center;
    context.read<AppState>().loadNearbySpots(center);
  }

  void _applyCameraState(MapCamera camera) {
    final photos = _photosAreUseful(camera.zoom);
    final zoomChangedCluster =
        (camera.zoom < 12.2) != (_zoom < 12.2) ||
        (camera.zoom - _zoom).abs() >= 0.8;
    final buffered = _bufferedBounds;
    final outsideBuffer =
        buffered == null || !buffered.containsBounds(camera.visibleBounds);
    if (!outsideBuffer && photos == _showPhotoPins && !zoomChangedCluster) {
      return;
    }
    setState(() {
      if (outsideBuffer) {
        _bufferedBounds = _buffered(camera.visibleBounds);
      }
      _zoom = camera.zoom;
      _showPhotoPins = photos;
    });
  }

  static bool _photosAreUseful(double zoom) => zoom >= 11.5;

  /// Pads the viewport generously so panning or minor zooming stays inside
  /// the already-built marker set without triggering setState.
  static LatLngBounds _buffered(LatLngBounds bounds) {
    final latPad = (bounds.north - bounds.south) * 0.6;
    final lngPad = (bounds.east - bounds.west) * 0.6;
    return LatLngBounds(
      LatLng(
        (bounds.south - latPad).clamp(-85.0, 85.0),
        (bounds.west - lngPad).clamp(-180.0, 180.0),
      ),
      LatLng(
        (bounds.north + latPad).clamp(-85.0, 85.0),
        (bounds.east + lngPad).clamp(-180.0, 180.0),
      ),
    );
  }

  /// Groups nearby pins into lightweight clusters when zoomed far out.
  ({List<Spot> singles, List<_SpotCluster> clusters}) _clusterOrPins(
    List<Spot> visible, {
    required bool enableClustering,
  }) {
    if (!enableClustering || _zoom >= 12.2 || visible.length <= 16) {
      return (singles: visible, clusters: const []);
    }

    final cellDeg = 0.035 * math.pow(2, (12.0 - _zoom).clamp(0.0, 7.0));
    final buckets = <String, List<Spot>>{};
    for (final spot in visible) {
      if (spot.id == _selectedId) continue;
      final gx = (spot.location.longitude / cellDeg).floor();
      final gy = (spot.location.latitude / cellDeg).floor();
      final key = '$gx:$gy';
      (buckets[key] ??= []).add(spot);
    }

    final singles = <Spot>[];
    final clusters = <_SpotCluster>[];
    for (final group in buckets.values) {
      if (group.length == 1) {
        singles.add(group.first);
      } else {
        var latSum = 0.0;
        var lngSum = 0.0;
        for (final s in group) {
          latSum += s.location.latitude;
          lngSum += s.location.longitude;
        }
        clusters.add(
          _SpotCluster(
            center: LatLng(latSum / group.length, lngSum / group.length),
            spots: group,
          ),
        );
      }
    }
    if (_selectedId != null) {
      for (final s in visible) {
        if (s.id == _selectedId) {
          singles.add(s);
          break;
        }
      }
    }
    return (singles: singles, clusters: clusters);
  }

  /// The subset of [spots] whose pins are worth building right now. The
  /// selected spot is always kept so its card never outlives its pin.
  List<Spot> _visibleInViewport(List<Spot> spots) {
    final bounds = _bufferedBounds;
    if (bounds == null) return spots;
    var visible = <Spot>[];
    for (final spot in spots) {
      if (bounds.contains(spot.location)) visible.add(spot);
    }
    // A dense city should never build thousands of pins in one frame. The best
    // rated survive; the selected spot is re-added below so its pin never
    // disappears from under its own card.
    if (visible.length > 260) {
      visible.sort((a, b) => b.rating.compareTo(a.rating));
      visible = visible.sublist(0, 260);
    }
    final selected = _selectedId;
    if (selected != null && !visible.any((spot) => spot.id == selected)) {
      for (final spot in spots) {
        if (spot.id == selected) {
          visible.add(spot);
          break;
        }
      }
    }
    return visible;
  }

  Spot? _selectedIn(List<Spot> spots) {
    if (_selectedId == null) return null;
    for (final spot in spots) {
      if (spot.id == _selectedId) return spot;
    }
    return null;
  }

  @override
  void dispose() {
    _cameraThrottle?.cancel();
    _searchDebounce?.cancel();
    MapScreen.focusRequest.removeListener(_onFocusRequested);
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  List<Spot> _visible(AppState state) {
    final rawSpots = state.spots;
    final origin = state.referenceLocation;
    final personalize = state.personalizeFeed;
    if (_memoVersion == state.spotsVersion &&
        _memoFilter == _filterCategoryId &&
        _memoQuery == _query &&
        _memoSort == _sort &&
        _memoOrigin == origin &&
        _memoPersonalize == personalize) {
      return _memoResult;
    }

    var list = spotsForFilter(rawSpots, _filterCategoryId).where((spot) {
      final query = _query.trim().toLowerCase();
      if (query.isEmpty) return true;
      return spot.title.toLowerCase().contains(query) ||
          spot.city.toLowerCase().contains(query) ||
          spot.tags.any((tag) => tag.toLowerCase().contains(query));
    }).toList();

    switch (_sort) {
      case _MapSort.recommended:
        list = SpotRanking.recommend(
          list,
          state.interestProfile,
          userLocation: state.hasReferenceFix ? origin : null,
          diversify: false,
        );
      case _MapSort.nearest:
        list.sort(
          (a, b) => state
              .distanceKm(origin, a)
              .compareTo(state.distanceKm(origin, b)),
        );
      case _MapSort.topRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case _MapSort.saved:
        list.sort((a, b) => b.saveCount.compareTo(a.saveCount));
    }

    // Any real pipeline recompute makes the previously built markers stale,
    // even when the mutation came from local setState rather than AppState.
    _visibleRevision++;
    _memoVersion = state.spotsVersion;
    _memoFilter = _filterCategoryId;
    _memoQuery = _query;
    _memoSort = _sort;
    _memoOrigin = origin;
    _memoPersonalize = personalize;
    _memoResult = list;
    return list;
  }

  Future<void> _goToMyLocation() async {
    final state = context.read<AppState>();
    final outcome = await runLocationFlow(context, appState: state);
    if (!mounted) return;

    if (outcome != LocationOutcome.granted || state.userLocation == null) {
      return;
    }

    _moveMap(
      LatLng(state.userLocation!.latitude, state.userLocation!.longitude),
      14,
    );
  }

  Future<void> _openSortSheet() async {
    final selected = await showModalBottomSheet<_MapSort>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget option(_MapSort value, IconData icon, String label) {
          final active = value == _sort;
          return ListTile(
            onTap: () => Navigator.of(sheetContext).pop(value),
            leading: Icon(
              icon,
              color: active ? AppColors.accent : AppColors.textSecondary,
            ),
            title: Text(
              label,
              style: TextStyle(
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            trailing: active
                ? const Icon(Icons.check_rounded, color: AppColors.accent)
                : null,
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Sort spots',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              option(
                _MapSort.recommended,
                Icons.auto_awesome_rounded,
                'Recommended for you',
              ),
              option(_MapSort.nearest, Icons.near_me_rounded, 'Nearest'),
              option(
                _MapSort.topRated,
                Icons.star_outline_rounded,
                'Top rated',
              ),
              option(
                _MapSort.saved,
                Icons.bookmark_outline_rounded,
                'Most saved',
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => _sort = selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final settings = context.watch<SettingsState>();
    final allSpots = _visible(state);
    final viewportSpots = _visibleInViewport(allSpots);
    final grouped = _clusterOrPins(
      viewportSpots,
      enableClustering: settings.clusterMapPins,
    );
    final selected = _selectedIn(allSpots);
    final origin = state.referenceLocation;
    _centerOnUserOnce(state);

    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: state.hasUserLocation
                  ? origin
                  : AppState.fallbackCenter,
              initialZoom: 12.5,
              minZoom: 4,
              maxZoom: 18,
              backgroundColor: AppColors.mapBackground,
              interactionOptions: const InteractionOptions(
                flags:
                    InteractiveFlag.drag |
                    InteractiveFlag.pinchZoom |
                    InteractiveFlag.doubleTapZoom |
                    InteractiveFlag.flingAnimation,
              ),
              onPositionChanged: (camera, _) => _onCameraChanged(camera),
              onMapEvent: _onMapEvent,
              onMapReady: () {
                final camera = _mapController.camera;
                setState(() {
                  _mapReady = true;
                  _zoom = camera.zoom;
                  _bufferedBounds = _buffered(camera.visibleBounds);
                  _showPhotoPins = _photosAreUseful(camera.zoom);
                });
                final focus = _pendingFocus;
                if (focus != null) {
                  _pendingFocus = null;
                  _moveMap(focus, 15);
                } else if (state.hasUserLocation) {
                  _lastCenteredLocation = state.referenceLocation;
                  _moveMap(state.referenceLocation, 13.5);
                }
              },
              // Deliberately left empty — deselection is handled by tapping the
              // floating card's close button or by changing filters. The map's
              // onTap fires 250ms after a marker tap (to distinguish from
              // double-tap zoom), which would wrongly clear a just-made selection.
              onTap: (_, _) {
                if (_selectedId == null) return;
                // Marker taps set this; the map's own tap lags behind a marker
                // tap and must not dismiss the card the user just opened.
                final last = _lastMarkerTap;
                if (last != null &&
                    DateTime.now().difference(last) <
                        const Duration(milliseconds: 400)) {
                  return;
                }
                setState(() => _selectedId = null);
              },
            ),
            children: [
              MapTileLayers(
                key: _tilesKey,
                style: _activeStyle,
                onFallback: _onFallback,
              ),
              RepaintBoundary(
                child: MarkerLayer(
                  markers: _markers(
                    state: state,
                    settings: settings,
                    singles: grouped.singles,
                    clusters: grouped.clusters,
                  ),
                ),
              ),
              MapAttribution(style: _activeStyle),
            ],
          ),
        ),

        // Search bar.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        _searchDebounce?.cancel();
                        _searchDebounce = Timer(
                          const Duration(milliseconds: 200),
                          () {
                            if (mounted) setState(() => _query = value);
                          },
                        );
                      },
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                      ),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search spots or cities',
                        fillColor: const Color(0xF70F0F11),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchDebounce?.cancel();
                                  _searchController.clear();
                                  setState(() => _query = '');
                                  FocusManager.instance.primaryFocus?.unfocus();
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.textSecondary,
                                  size: 18,
                                ),
                              ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(
                            color: AppColors.hairline,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(
                            color: AppColors.hairline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(
                            color: Color(0x4DFFFFFF),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PressButton(
                    semanticLabel: 'Sort spots',
                    onTap: _openSortSheet,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xF70F0F11),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.hairline),
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        color: AppColors.textPrimary,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // One status slot so the loading chip, the fallback notice and the
        // failure panel can never stack on top of each other.
        Positioned(
          top: 116,
          left: 24,
          right: 24,
          child: _tilesFailed
              ? MapUnavailableView(
                  styleLabel: _activeStyle.label,
                  onRetry: _retryTiles,
                )
              : _fallbackNotice != null
              ? _FallbackNotice(
                  text: _fallbackNotice!,
                  onDismiss: () => setState(() => _fallbackNotice = null),
                )
              : IgnorePointer(
                  child: AnimatedOpacity(
                    duration: AppMotion.instant,
                    opacity: _mapReady ? 0 : 1,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE61A1A1D),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.hairline),
                        ),
                        child: Text(
                          'Loading your map…',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
        ),

        // Filter chips.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 66),
              child: SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: spotFilters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final filter = spotFilters[i];
                    final active = filter.categoryId == _filterCategoryId;
                    return GestureDetector(
                      onTap: () => setState(() {
                        // Tapping the active chip clears it; "All" always
                        // resets the filter.
                        _filterCategoryId =
                            filter.categoryId == null || active
                                ? null
                                : filter.categoryId;
                        // No _visible() here: a chip tap already rebuilds and
                        // the selected card disappears via _selectedIn().
                      }),
                      child: AnimatedContainer(
                        duration: AppMotion.instant,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.action
                              : const Color(0xF70F0F11),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active
                                ? AppColors.action
                                : AppColors.hairline,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (active) ...[
                              Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: AppColors.onAction,
                              ),
                              const SizedBox(width: 5),
                            ],
                            Text(
                              filter.label,
                              style: TextStyle(
                                color: active
                                    ? AppColors.onAction
                                    : AppColors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: active
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),

        // One control column: fit all pins, share my location, go to my
        // location. It lifts above the spot card so the two never overlap.
        AnimatedPositioned(
          duration: AppMotion.quick,
          curve: AppMotion.easeOut,
          right: 16,
          bottom: selected != null ? 188 : 76,
          child: Column(
            children: [
              if (allSpots.length > 1)
                _MapControl(
                  icon: Icons.fit_screen_rounded,
                  semanticLabel: 'Fit all spots on the map',
                  onTap: () => _fitSpots(allSpots),
                ),
              if (allSpots.length > 1) const SizedBox(height: 8),
              if (state.hasReferenceFix)
                _MapControl(
                  icon: Icons.ios_share_rounded,
                  semanticLabel: 'Share my location',
                  onTap: () {
                    final point = state.referenceLocation;
                    shareLocationLink(
                      context,
                      lat: point.latitude,
                      lng: point.longitude,
                      title: 'My location',
                    );
                  },
                ),
              if (state.hasReferenceFix) const SizedBox(height: 8),
              _MapControl(
                icon: Icons.my_location_rounded,
                semanticLabel: 'Go to my location',
                loading: state.locationLoading,
                onTap: _goToMyLocation,
              ),
            ],
          ),
        ),

        if (allSpots.isEmpty)
          Positioned(
            top: 130,
            left: 24,
            right: 24,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: const Text(
                  'No spots match this filter',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ),

        // Floating spot card, animated in and out as the selection changes.
        Positioned(
          left: 0,
          right: 0,
          bottom: 76,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AnimatedSwitcher(
                  duration: AppMotion.quick,
                  switchInCurve: AppMotion.easeOut,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.12),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: selected == null
                      ? const SizedBox.shrink(key: ValueKey('no-selection'))
                      : _PlaceCard(
                          key: ValueKey(selected.id),
                          spot: selected,
                          distanceKm: state.hasUserLocation
                              ? state.distanceKm(origin, selected)
                              : null,
                          onClose: () => setState(() => _selectedId = null),
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Builds the marker list once per meaningful state change. Camera frames
  /// only change [_latestCamera] (throttled by [_cameraThrottle]), so they reuse
  /// the exact same list instance and `MarkerLayer` keeps its projection cache.
  List<Marker> _markers({
    required AppState state,
    required SettingsState settings,
    required List<Spot> singles,
    required List<_SpotCluster> clusters,
  }) {
    final bounds = _bufferedBounds;
    // A coarse zoom bucket avoids rebuilding on sub-threshold camera settles,
    // but the 12.2 clustering switch must be exact.
    final key = [
      state.spotsVersion,
      _visibleRevision,
      (_zoom * 2).round(),
      _zoom >= 12.2,
      _showPhotoPins,
      _selectedId,
      bounds?.north.toStringAsFixed(6),
      bounds?.south.toStringAsFixed(6),
      bounds?.east.toStringAsFixed(6),
      bounds?.west.toStringAsFixed(6),
      settings.mapPhotoPins,
      settings.clusterMapPins,
      state.userLocation != null,
      _photoPinCap,
    ].join('|');
    final cached = _memoMarkers;
    if (cached != null && key == _memoMarkersKey) return cached;

    final showPhoto = settings.mapPhotoPins && _showPhotoPins;
    final photoIds = <String>{};
    if (showPhoto && singles.length > _photoPinCap) {
      // Hundreds of network images decoded in one frame is the single biggest
      // source of map jank. Keep the nearest pins as photos; the rest get the
      // cheap glyph pin and still participate in tap/selection.
      const distance = Distance();
      final center = bounds?.center ?? state.referenceLocation;
      final nearest = [...singles]..sort((a, b) => distance
          .as(LengthUnit.Kilometer, center, a.location)
          .compareTo(distance.as(LengthUnit.Kilometer, center, b.location)));
      photoIds.addAll(
        nearest.take(_photoPinCap).map((spot) => spot.id),
      );
    }

    final markers = <Marker>[
      if (state.userLocation != null)
        Marker(
          point: state.referenceLocation,
          width: 34,
          height: 34,
          child: const PulsingLocationDot(),
        ),
      for (final cluster in clusters)
        Marker(
          point: cluster.center,
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _fitSpots(cluster.spots),
            child: SpotClusterPin(count: cluster.spots.length),
          ),
        ),
      // Unselected pins first, then the selected one, so the active pin is
      // never buried under a neighbour.
      for (final spot in singles)
        if (spot.id != _selectedId)
          _spotMarker(
            spot: spot,
            selected: false,
            showPhoto: showPhoto &&
                (photoIds.isEmpty || photoIds.contains(spot.id)),
          ),
      for (final spot in singles)
        if (spot.id == _selectedId)
          _spotMarker(
            spot: spot,
            selected: true,
            showPhoto: settings.mapPhotoPins,
          ),
    ];

    _memoMarkers = markers;
    _memoMarkersKey = key;
    return markers;
  }

  Marker _spotMarker({
    required Spot spot,
    required bool selected,
    required bool showPhoto,
  }) {
    final width =
        selected ? MapPinMetrics.selectedWidth : MapPinMetrics.width;
    final height =
        selected ? MapPinMetrics.selectedHeight : MapPinMetrics.height;

    final pin = SpotPin(
      spot: spot,
      selected: selected,
      showPhoto: showPhoto,
    );

    // Only the active pin animates. A TweenAnimationBuilder per marker would
    // spawn a ticker for every pin on the map and rebuild them all on each
    // camera settle.
    final Widget child = selected
        ? TweenAnimationBuilder<double>(
            duration: AppMotion.quick,
            curve: AppMotion.easeOut,
            tween: Tween(begin: 0.82, end: 1.0),
            builder: (context, scale, pin) =>
                Transform.scale(scale: scale, child: pin),
            child: pin,
          )
        : pin;

    // The tail tip is the anchor, so the pin points at the coordinate.
    return Marker(
      point: spot.location,
      width: width,
      height: height,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          _lastMarkerTap = DateTime.now();
          setState(() => _selectedId = spot.id);
          _moveMap(spot.location, 15);
        },
        behavior: HitTestBehavior.opaque,
        child: child,
      ),
    );
  }

  void _fitSpots(List<Spot> spots) {
    if (!_mapReady || spots.isEmpty) return;
    if (spots.length == 1) {
      _moveMap(spots.first.location, 15);
      return;
    }
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(
            spots.map((spot) => spot.location).toList(),
          ),
          padding: const EdgeInsets.all(64),
          maxZoom: 16,
        ),
      );
    } catch (_) {
      // A map that has not laid out yet can be fitted on the next build.
    }
  }
}

/// A single circular glass control on the map.
class _MapControl extends StatelessWidget {
  const _MapControl({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.loading = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return PressButton(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: const Color(0xF70F0F11),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x2EFFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: loading
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, color: AppColors.textPrimary, size: 20),
      ),
    );
  }
}

/// A dismissible chip explaining that the basemap fell back for this session.
class _FallbackNotice extends StatelessWidget {
  const _FallbackNotice({required this.text, required this.onDismiss});

  final String text;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.only(left: 14, right: 4, top: 4, bottom: 4),
        decoration: BoxDecoration(
          color: const Color(0xE61A1A1D),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label: 'Dismiss',
              child: InkWell(
                onTap: onDismiss,
                customBorder: const CircleBorder(),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: AppColors.textSecondary,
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

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    super.key,
    required this.spot,
    this.distanceKm,
    this.onClose,
  });

  final Spot spot;
  final double? distanceKm;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<AppState>().isSaved(spot.id);
    final metric = context.watch<SettingsState>().metricUnits;

    return GestureDetector(
      onTap: () => openSpot(context, spot),
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: const Color(0xF2121214),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.hairline),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SpotImage(photo: spot.coverPhoto, width: 64, height: 64),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    spot.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: AppColors.star,
                        size: 13,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        spot.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        ' (${formatCount(spot.reviewCount)})',
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.near_me_rounded,
                        color: AppColors.textFaint,
                        size: 12,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          distanceKm != null
                              ? formatDistance(distanceKm!, metric: metric)
                              : spot.city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    spot.bestTime != null
                        ? 'Best view in ${spot.city} · ${spot.bestTime}'
                        : 'Best view in ${spot.city}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  label: saved ? 'Remove from saved' : 'Save spot',
                  child: IconButton(
                    onPressed: () => toggleSaveWithFeedback(context, spot),
                    tooltip: saved ? 'Remove from saved' : 'Save spot',
                    constraints: const BoxConstraints(
                      minWidth: AppLayout.minTapTarget,
                      minHeight: 44,
                    ),
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_outline_rounded,
                      color: saved ? AppColors.star : AppColors.textSecondary,
                      size: 21,
                    ),
                  ),
                ),
                if (onClose != null)
                  Semantics(
                    button: true,
                    label: 'Close place card',
                    child: IconButton(
                      onPressed: onClose,
                      tooltip: 'Close',
                      constraints: const BoxConstraints(
                        minWidth: AppLayout.minTapTarget,
                        minHeight: 40,
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textFaint,
                        size: 18,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotCluster {
  const _SpotCluster({required this.center, required this.spots});

  final LatLng center;
  final List<Spot> spots;
}
