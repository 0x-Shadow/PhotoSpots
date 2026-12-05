import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../data/spot_repository.dart';
import '../map/map_tile_layers.dart';
import '../map/tile_sources.dart';
import '../services/geocoding.dart';
import '../services/photo_compression.dart';
import '../services/photo_format.dart';
import '../services/photo_metadata.dart';
import '../services/photo_picker.dart';
import '../state/app_state.dart';
import '../widgets/photo_360_viewer.dart';
import '../state/auth_state.dart';
import '../state/location_outcome.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/location_prompt.dart';
import '../widgets/map_pin.dart';
import '../widgets/spot_details_form.dart';
import 'auth_screen.dart';
import 'legal_screen.dart';

/// Streamlined 2-step spot composer:
///   1. Pick or capture a photo (EXIF GPS is read locally before compression).
///   2. Fine-tune the pin, add a title/tags, and publish in one tap.
class SubmitScreen extends StatefulWidget {
  const SubmitScreen({super.key, this.initialStep = 0});

  /// Optional entry step — tests use `initialStep: 1` to inspect the map/form.
  final int initialStep;

  static LatLng initialPin(AppState state, {LatLng? mapCenter}) {
    if (state.hasCachedFix) return state.referenceLocation;
    return mapCenter ?? AppState.fallbackCenter;
  }

  @override
  State<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends State<SubmitScreen> {
  late int _step = widget.initialStep.clamp(0, 1);
  bool _usingDemoSeed = false;

  final _draft = SpotDraftController();
  final _geocoder = const GeocodingService();
  final _searchController = TextEditingController();
  final _mapController = MapController();

  Timer? _searchTimer;
  Timer? _reverseTimer;

  Uint8List? _photoBytes;
  PhotoLocation? _photoLocation;
  // Multi-photo draft: every photo picked for this spot, plus the index of the
  // cover / "best" photo that leads the gallery. Original bytes are inspected
  // for GPS/XMP first; safe, compressed JPEG bytes are used for preview/upload.
  // Photos without GPS still upload; only photos carrying GPS move the pin.
  final List<Uint8List> _photoBytesList = [];
  final List<PhotoLocation?> _photoLocations = [];
  // 360° detection on RAW bytes (before compression strips XMP metadata).
  final List<bool> _is360List = [];
  int _coverIndex = 0;
  LatLng _pinned = AppState.fallbackCenter;
  String _address = '';
  bool _cityManual = false;
  bool _searching = false;
  bool _searchFailed = false;
  bool _searchEmpty = false;
  bool _resolving = false;
  bool _mapReadyForPin = false;
  LatLng? _pendingCenter;
  LatLng? _suppressCenterAt;
  bool _streetFallback = false;
  bool _submitting = false;
  List<PlaceSuggestion> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      setState(() {
        _pinned = SubmitScreen.initialPin(state);
        _usingDemoSeed = !state.hasCachedFix;
      });
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _reverseTimer?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos(ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final List<Uint8List> rawOriginals;
      if (source == ImageSource.camera) {
        final picker = ImagePicker();
        final image = await picker.pickImage(
          source: ImageSource.camera,
          requestFullMetadata: true,
        );
        if (image == null) return;
        rawOriginals = [await image.readAsBytes()];
      } else {
        // Prefer the native Android picker, which reads unredacted original
        // bytes so EXIF GPS survives. Fall back to image_picker (iOS/tests).
        final native = await PhotoPicker.pickMultiBytes();
        if (native != null) {
          if (native.isEmpty) return;
          rawOriginals = native;
        } else {
          final picker = ImagePicker();
          final picked = await picker.pickMultiImage(requestFullMetadata: true);
          if (picked.isEmpty) return;
          rawOriginals = <Uint8List>[];
          for (final file in picked) {
            rawOriginals.add(await file.readAsBytes());
          }
        }
      }
      if (rawOriginals.isEmpty || !mounted) return;

      final added = <Uint8List>[];
      final locations = <PhotoLocation?>[];
      final addedIs360 = <bool>[];
      PhotoLocation? firstGps;

      for (final originalBytes in rawOriginals) {
        final gps = PhotoMetadata.readGps(originalBytes);
        final is360 = PhotoFormat.is360Equirectangular(originalBytes);
        firstGps ??= gps;

        // Keep raw bytes out of public storage, but use safe converted output
        // for both preview and upload. This also handles raw/HEIC originals
        // that the platform image decoder cannot reliably display directly.
        final uploadBytes = await compressForUpload(originalBytes);
        added.add(uploadBytes);
        locations.add(gps);
        addedIs360.add(is360);
      }

      if (!mounted) return;
      setState(() {
        _photoBytesList.addAll(added);
        _photoLocations.addAll(locations);
        _is360List.addAll(addedIs360);
        if (_photoBytes == null) {
          _photoBytes = added.first;
          _coverIndex = _photoBytesList.length - added.length;
        }
        _photoLocation = firstGps ?? _photoLocation;
        _step = 1;
      });

      final gpsApplied = firstGps != null;
      if (gpsApplied) {
        _applyPhotoLocation(firstGps);
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Photo location detected — the pin uses where the photo was taken.',
            ),
          ),
        );
      } else if (added.isNotEmpty) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'No GPS in this photo — set the pin on the map. If your camera '
              'saves location, allow photo access so the app can read it.',
            ),
          ),
        );
      }
    } catch (error, stack) {
      // Never hide the reason: a picker/permission/decoder failure and an
      // unsupported file need different fixes, and the message is the only
      // thing the person holding the phone can act on.
      debugPrint('Photo pick failed ($source): $error\n$stack');
      if (!navigator.mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Could not open the camera. $error'
                : 'Could not read that photo. $error',
          ),
        ),
      );
    }
  }

  /// Marks the photo at [index] as the cover / "best" photo that leads the
  /// spot gallery.
  void _setCover(int index) {
    if (index < 0 || index >= _photoBytesList.length) return;
    setState(() {
      _coverIndex = index;
      _photoBytes = _photoBytesList[index];
      _photoLocation = _photoLocations[index];
    });
  }

  void _removePhoto(int index) {
    if (index < 0 || index >= _photoBytesList.length) return;
    setState(() {
      final removingCover = _coverIndex == index;
      _photoBytesList.removeAt(index);
      _photoLocations.removeAt(index);
      _is360List.removeAt(index);
      if (_photoBytesList.isEmpty) {
        _photoBytes = null;
        _photoLocation = null;
        _coverIndex = 0;
        return;
      }

      if (removingCover) {
        _coverIndex = index.clamp(0, _photoBytesList.length - 1);
      } else if (_coverIndex > index) {
        // Keep the same cover photo when an earlier thumbnail shifts it left.
        _coverIndex--;
      }
      _coverIndex = _coverIndex.clamp(0, _photoBytesList.length - 1);
      _photoBytes = _photoBytesList[_coverIndex];
      _photoLocation = _photoLocations[_coverIndex];
    });
  }

  void _applyPhotoLocation(PhotoLocation gps) {
    final point = LatLng(gps.latitude, gps.longitude);
    setState(() {
      _pinned = point;
      _address = '';
      _resolving = true;
      _usingDemoSeed = false;
      _cityManual = false;
    });
    _movePin(point);
    _resolveAddress(point);
  }

  /// Moves the map to [point], or records it until the map reports ready.
  void _movePin(LatLng point) {
    if (!_mapReadyForPin) {
      _pendingCenter = point;
      return;
    }
    _suppressCenterAt = point;
    try {
      _mapController.move(point, 15);
    } catch (_) {
      _suppressCenterAt = null;
    }
  }

  void _onMapReady() {
    _mapReadyForPin = true;
    final pending = _pendingCenter;
    if (pending == null) return;
    _pendingCenter = null;
    _movePin(pending);
  }

  void _onCenterChanged(LatLng point) {
    final suppressed = _suppressCenterAt;
    if (suppressed != null) {
      _suppressCenterAt = null;
      if ((suppressed.latitude - point.latitude).abs() < 1e-6 &&
          (suppressed.longitude - point.longitude).abs() < 1e-6) {
        return;
      }
    }
    if ((_pinned.latitude - point.latitude).abs() < 1e-7 &&
        (_pinned.longitude - point.longitude).abs() < 1e-7) {
      return;
    }
    setState(() {
      _pinned = point;
      _address = '';
      _resolving = true;
    });
    _resolveAddress(point);
  }

  void _resolveAddress(LatLng point) {
    _reverseTimer?.cancel();
    _reverseTimer = Timer(const Duration(milliseconds: 450), () async {
      final place = await _geocoder.reverse(point.latitude, point.longitude);
      if (!mounted) return;
      if ((_pinned.latitude - point.latitude).abs() > 1e-7 ||
          (_pinned.longitude - point.longitude).abs() > 1e-7) {
        return;
      }
      setState(() {
        _resolving = false;
        if (place == null) {
          _cityManual = true;
          return;
        }
        _address = place.label;
        _draft.city = place.city;
        _cityManual = place.city.isEmpty;
        if (_draft.name.isEmpty) {
          _draft.name = place.label.split(',').first.trim();
        }
      });
    });
  }

  void _search(String query) {
    _searchTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _suggestions = const [];
        _searchFailed = false;
        _searchEmpty = false;
      });
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 450), () async {
      setState(() {
        _searching = true;
        _searchFailed = false;
        _searchEmpty = false;
      });
      final result = await _geocoder.searchPlaces(query);
      if (!mounted) return;
      setState(() {
        _suggestions = result.results;
        _searching = false;
        _searchFailed = result.failed;
        _searchEmpty = result.results.isEmpty && !result.failed;
      });
    });
  }

  void _chooseSuggestion(PlaceSuggestion suggestion) {
    final point = LatLng(suggestion.lat, suggestion.lng);
    _reverseTimer?.cancel();
    setState(() {
      _pinned = point;
      _address = suggestion.label;
      _suggestions = const [];
      _searchEmpty = false;
      _searchFailed = false;
      _resolving = false;
      _usingDemoSeed = false;
      _cityManual = suggestion.city.isEmpty;
      _draft
        ..city = suggestion.city
        ..name = suggestion.label.split(',').first.trim();
    });
    try {
      _mapController.move(point, 15);
    } catch (_) {}
  }

  Future<void> _useMyLocation() async {
    final state = context.read<AppState>();
    final outcome = await runLocationFlow(context, appState: state);
    if (!mounted || outcome != LocationOutcome.granted) return;
    final position = state.userLocation;
    if (position == null) return;
    final point = LatLng(position.latitude, position.longitude);
    setState(() {
      _pinned = point;
      _address = '';
      _resolving = true;
      _usingDemoSeed = false;
    });
    try {
      _mapController.move(point, 15);
    } catch (_) {}
    _resolveAddress(point);
  }

  Future<void> _publish() async {
    if (_submitting) return;
    if (!_draft.canPublish) {
      // The publish action lives in the pinned footer now, so the form's own
      // inline error needs a rebuild and a spoken reason on the same tap.
      setState(() => _draft.submitted = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give the spot a name to publish.')),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final app = context.read<AppState>();
    setState(() => _submitting = true);

    try {
      // EXIF GPS/XMP were read from the original at pick time. The lists contain
      // safe, compressed, metadata-free output ready for preview and upload.
      // The cover (best) photo goes with the spot; every additional photo follows.
      final coverBytes = _photoBytes;
      final coverIs360 = _coverIndex >= 0 && _coverIndex < _is360List.length
          ? _is360List[_coverIndex]
          : false;
      final spot = await app.submitSpot(
        title: _draft.name.trim(),
        description: _draft.tip.trim().isEmpty
            ? 'A photo spot shared by the ${AppInfo.name} community.'
            : _draft.tip.trim(),
        location: _pinned,
        city: _draft.city.trim(),
        tags: _draft.tags.toList(),
        bestTime: _draft.bestTime,
        focalLength: _draft.focalLength,
        tripodFriendly: _draft.tripodFriendly,
        accessNote: _draft.accessNote.trim(),
        photoBytes: coverBytes,
        photoIs360: coverIs360,
      );

      // Add the remaining photos to the spot gallery.
      if (_photoBytesList.length > 1 && mounted) {
        var added = 0;
        for (var i = 0; i < _photoBytesList.length; i++) {
          if (i == _coverIndex) continue;
          await app.addSpotPhoto(
            spotId: spot.id,
            photoBytes: _photoBytesList[i],
            photoIs360: i < _is360List.length ? _is360List[i] : false,
          );
          added++;
        }
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              added == 0
                  ? 'Spot added to the map.'
                  : 'Spot added with ${added + 1} photo${added + 1 == 1 ? '' : 's'}.',
            ),
          ),
        );
      }
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Spot added to the map')),
      );
    } catch (error) {
      if (!mounted) return;
      // Keep the real backend reason visible instead of hiding RLS/schema/
      // storage failures behind a retry loop that cannot work.
      debugPrint('Could not publish spot: $error');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is AppException
                ? error.message
                : 'Could not publish this spot. Please try again.\n$error',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _back() {
    if (_step > 0 && widget.initialStep == 0) {
      setState(() => _step = 0);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();

    // Restrict publishing to real accounts when the backend is active.
    if (!auth.canContribute) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('Share a spot'),
        ),
        body: SafeArea(
          child: ResponsiveBody(
            maxWidth: 460,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset(
                      'assets/images/upload_hero.jpg',
                      width: 180,
                      height: 180,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Sign in to share spots',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Publishing is restricted to signed-in accounts so '
                    'contributors get credit and the map stays spam-free.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  PressButton(
                    semanticLabel: 'Sign in or create account',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const AuthScreen())),
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.action,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Sign in or create account',
                        style: TextStyle(
                          color: AppColors.onAction,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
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

    return PopScope(
      canPop: _step == 0 || widget.initialStep != 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: PressButton(
            semanticLabel: _step == 0 ? 'Close' : 'Back',
            onTap: _back,
            child: Container(
              width: 44,
              height: 44,
              margin: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
              ),
              child: Icon(
                _step == 0 ? Icons.close_rounded : Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
            ),
          ),
          title: Text(_step == 0 ? 'New Spot' : 'Add details'),
          centerTitle: true,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Center(child: _StepProgress(step: _step, total: 2)),
            ),
          ],
        ),
        body: SafeArea(
          child: ResponsiveBody(
            maxWidth: 640,
            child: Column(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.quick,
                    child: _step == 0
                        ? _PhotoStudioStep(
                            key: const ValueKey('step-photo'),
                            photoBytesList: _photoBytesList,
                            photoLocations: _photoLocations,
                            coverPhotoBytes: _photoBytes ?? Uint8List(0),
                            coverLocation: _photoLocation,
                            coverIndex: _coverIndex,
                            coverIs360: _is360List.isNotEmpty
                                ? _is360List[_coverIndex]
                                : false,
                            onPickPhotos: _pickPhotos,
                            onSetCover: _setCover,
                            onRemovePhoto: _removePhoto,
                          )
                        : _PinAndDetailsStep(
                            key: const ValueKey('step-details'),
                            photoBytes: _photoBytes,
                            photoLocation: _photoLocation,
                            pinned: _pinned,
                            usingDemoSeed: _usingDemoSeed,
                            address: _address,
                            cityEditable: _cityManual,
                            suggestions: _suggestions,
                            searching: _searching,
                            searchFailed: _searchFailed,
                            searchEmpty: _searchEmpty,
                            resolving: _resolving,
                            submitting: _submitting,
                            streetFallback: _streetFallback,
                            draft: _draft,
                            mapController: _mapController,
                            searchController: _searchController,
                            onChangePhoto: () => setState(() => _step = 0),
                            onSearch: _search,
                            onChoose: _chooseSuggestion,
                            onCenterChanged: _onCenterChanged,
                            onTapPoint: (point) {
                              try {
                                _mapController.move(
                                  point,
                                  _mapController.camera.zoom,
                                );
                              } catch (_) {}
                            },
                            onMapReady: _onMapReady,
                            onUseMyLocation: _useMyLocation,
                            onFallback: () {
                              if (!_streetFallback) {
                                setState(() => _streetFallback = true);
                              }
                            },
                            onPublish: _publish,
                          ),
                  ),
                ),
                _ComposerFooter(
                  step: _step,
                  photoReady: _photoBytes != null,
                  submitting: _submitting,
                  onContinue: () => setState(() => _step = 1),
                  onPublish: _publish,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The persistent primary action. Pinned rather than parked at the end of a
/// long form, so publishing never means scrolling to find the button.
class _ComposerFooter extends StatelessWidget {
  const _ComposerFooter({
    required this.step,
    required this.photoReady,
    required this.submitting,
    required this.onContinue,
    required this.onPublish,
  });

  final int step;
  final bool photoReady;
  final bool submitting;
  final VoidCallback onContinue;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final ready = step == 0 ? photoReady : !submitting;
    final label = step == 0 ? 'Continue' : 'Publish spot';

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: PressButton(
          key: const ValueKey('composer_primary'),
          semanticLabel: label,
          enabled: ready,
          onTap: ready ? (step == 0 ? onContinue : onPublish) : () {},
          child: AnimatedContainer(
            duration: AppMotion.instant,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ready ? AppColors.action : const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.onAction,
                    ),
                  )
                : Text(
                    step == 0 && !photoReady
                        ? 'Add a photo to continue'
                        : label,
                    style: TextStyle(
                      color: ready ? AppColors.onAction : AppColors.textFaint,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Two-segment progress track: the current segment is lit and wider, the one
/// still to come is a hairline. Reads at a glance without a "step 1 of 2"
/// label the user has to parse.
class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${step + 1} of $total',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: AppMotion.quick,
              curve: AppMotion.easeOut,
              margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
              width: i == step ? 22 : 10,
              height: 4,
              decoration: BoxDecoration(
                color: i <= step
                    ? AppColors.textPrimary
                    : const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
        ],
      ),
    );
  }
}

class _PhotoStudioStep extends StatelessWidget {
  const _PhotoStudioStep({
    super.key,
    required this.photoBytesList,
    required this.photoLocations,
    required this.coverPhotoBytes,
    required this.coverLocation,
    required this.coverIndex,
    required this.coverIs360,
    required this.onPickPhotos,
    required this.onSetCover,
    required this.onRemovePhoto,
  });

  final List<Uint8List> photoBytesList;
  final List<PhotoLocation?> photoLocations;
  final Uint8List coverPhotoBytes;
  final PhotoLocation? coverLocation;
  final int coverIndex;
  final bool coverIs360;
  final ValueChanged<ImageSource> onPickPhotos;
  final ValueChanged<int> onSetCover;
  final ValueChanged<int> onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final hasPhoto = coverPhotoBytes.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        const Text(
          'Show the spot at its best',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 28,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Pick one or more photos. We read GPS on this device to place the pin, '
          'then strip personal metadata before upload.',
          style: theme.bodyMedium,
        ),
        const SizedBox(height: 22),
        if (!hasPhoto) ...[
          GestureDetector(
            onTap: () => onPickPhotos(ImageSource.gallery),
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 300,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0x26FFFFFF)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(27),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/upload_hero.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: AppColors.surfaceElevated),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x22000000),
                            Color(0x33000000),
                            Color(0xCC0A0A0B),
                          ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 18,
                      right: 18,
                      bottom: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tap to choose a photo',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'JPEG, PNG or HEIC · EXIF metadata stripped on upload',
                            style: TextStyle(
                              color: Color(0xCCFFFFFF),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StudioButton(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  filled: true,
                  onTap: () => onPickPhotos(ImageSource.gallery),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StudioButton(
                  icon: Icons.photo_camera_rounded,
                  label: 'Camera',
                  onTap: () => onPickPhotos(ImageSource.camera),
                ),
              ),
            ],
          ),
        ] else ...[
          Container(
            height: 220,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.45),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(27),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (coverIs360)
                    Photo360Viewer(
                      image: MemoryImage(coverPhotoBytes),
                      height: 220,
                    )
                  else
                    Image.memory(
                      coverPhotoBytes,
                      fit: BoxFit.cover,
                      cacheWidth: 1080,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: AppColors.surfaceElevated,
                        child: Center(
                          child: Icon(
                            Icons.image_outlined,
                            color: AppColors.textFaint,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x22000000),
                          Color(0x33000000),
                          Color(0xCC0A0A0B),
                        ],
                        stops: [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (coverLocation != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB3000000),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.success.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.gps_fixed_rounded,
                                  color: AppColors.success,
                                  size: 13,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'GPS detected · $coverLocation',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB3000000),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0x40FFFFFF),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_off_rounded,
                                  color: Color(0xCCFFFFFF),
                                  size: 13,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'No location in this photo — you\'ll place '
                                  'the pin next',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xB3000000),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Cover photo',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '${photoBytesList.length} photo${photoBytesList.length == 1 ? '' : 's'} · tap to pick cover',
            style: theme.bodySmall?.copyWith(color: AppColors.textFaint),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 88,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: photoBytesList.length,
              itemBuilder: (_, i) {
                final isCover = i == coverIndex;
                return GestureDetector(
                  onTap: () => onSetCover(i),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 94,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isCover ? AppColors.accent : Colors.transparent,
                        width: isCover ? 2.5 : 0,
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            photoBytesList[i],
                            fit: BoxFit.cover,
                            cacheWidth: 220,
                            errorBuilder: (_, _, _) => const ColoredBox(
                              color: AppColors.surfaceElevated,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: GestureDetector(
                            onTap: () => onRemovePhoto(i),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xCC000000),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        if (isCover)
                          Positioned(
                            left: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.center_focus_weak_rounded,
                                    color: Colors.white,
                                    size: 11,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Cover',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StudioButton(
                  icon: Icons.photo_library_rounded,
                  label: 'Add more',
                  filled: false,
                  onTap: () => onPickPhotos(ImageSource.gallery),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StudioButton(
                  icon: Icons.photo_camera_rounded,
                  label: 'Camera',
                  onTap: () => onPickPhotos(ImageSource.camera),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _StudioButton extends StatelessWidget {
  const _StudioButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return PressButton(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: filled ? AppColors.action : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: filled ? AppColors.action : AppColors.hairline,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: filled ? AppColors.onAction : AppColors.textPrimary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: filled ? AppColors.onAction : AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinAndDetailsStep extends StatelessWidget {
  const _PinAndDetailsStep({
    super.key,
    required this.photoBytes,
    required this.photoLocation,
    required this.pinned,
    required this.usingDemoSeed,
    required this.address,
    required this.cityEditable,
    required this.suggestions,
    required this.searching,
    required this.searchFailed,
    required this.searchEmpty,
    required this.resolving,
    required this.submitting,
    required this.streetFallback,
    required this.draft,
    required this.mapController,
    required this.searchController,
    required this.onChangePhoto,
    required this.onSearch,
    required this.onChoose,
    required this.onCenterChanged,
    required this.onTapPoint,
    required this.onMapReady,
    required this.onUseMyLocation,
    required this.onFallback,
    required this.onPublish,
  });

  final Uint8List? photoBytes;
  final PhotoLocation? photoLocation;
  final LatLng pinned;
  final bool usingDemoSeed;
  final String address;
  final bool cityEditable;
  final List<PlaceSuggestion> suggestions;
  final bool searching;
  final bool searchFailed;
  final bool searchEmpty;
  final bool resolving;
  final bool submitting;
  final bool streetFallback;
  final SpotDraftController draft;
  final MapController mapController;
  final TextEditingController searchController;
  final VoidCallback onChangePhoto;
  final ValueChanged<String> onSearch;
  final ValueChanged<PlaceSuggestion> onChoose;
  final ValueChanged<LatLng> onCenterChanged;
  final ValueChanged<LatLng> onTapPoint;
  final VoidCallback onMapReady;
  final VoidCallback onUseMyLocation;
  final VoidCallback onFallback;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final style = streetFallback
        ? TileSources.street
        : context.watch<SettingsState>().activeMapStyle;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
      children: [
        if (photoBytes != null) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    photoBytes!,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    cacheWidth: 160,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cover photo ready',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        photoLocation != null
                            ? 'Pinned from photo GPS · drag map to adjust'
                            : 'No photo GPS · drag map or search below',
                        style: theme.bodySmall?.copyWith(
                          color: photoLocation != null
                              ? AppColors.success
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onChangePhoto,
                  child: const Text('Change'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (usingDemoSeed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.textFaint,
                  size: 15,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'No saved location yet — showing the demo area.',
                    style: theme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            Text(
              'Where is it?',
              style: theme.titleMedium?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Divider(color: AppColors.hairline)),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: searchController,
          onChanged: onSearch,
          textInputAction: TextInputAction.search,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 14.5),
          decoration: InputDecoration(
            hintText: 'Search a place, city, or address',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: searching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : (searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            searchController.clear();
                            onSearch('');
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textFaint,
                            size: 18,
                          ),
                        )),
          ),
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.hairline),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: suggestions.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.hairline),
              itemBuilder: (_, i) {
                final s = suggestions[i];
                return InkWell(
                  onTap: () => onChoose(s),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          color: AppColors.accent,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.city.isNotEmpty
                                ? '${s.label} · ${s.city}'
                                : s.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        if (searchFailed || searchEmpty) ...[
          const SizedBox(height: 8),
          Text(
            searchFailed
                ? 'Search is unavailable right now. Drag the map to place the pin.'
                : 'No places found. Drag the map to place the pin.',
            style: theme.bodySmall,
          ),
        ],
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 250,
            child: Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController: mapController,
                    options: MapOptions(
                      initialCenter: pinned,
                      initialZoom: 14,
                      maxZoom: 18,
                      backgroundColor: AppColors.mapBackground,
                      interactionOptions: const InteractionOptions(
                        flags:
                            InteractiveFlag.drag |
                            InteractiveFlag.pinchZoom |
                            InteractiveFlag.doubleTapZoom |
                            InteractiveFlag.flingAnimation,
                      ),
                      onMapReady: onMapReady,
                      onTap: (_, point) => onTapPoint(point),
                      onPositionChanged: (camera, _) =>
                          onCenterChanged(camera.center),
                    ),
                    children: [
                      MapTileLayers(
                        style: style,
                        onFallback: (_) => onFallback(),
                      ),
                      MapAttribution(style: style),
                    ],
                  ),
                ),
                const Positioned.fill(
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.center,
                      child: FractionalTranslation(
                        translation: Offset(0, -0.5),
                        child: SpotPinPreview(),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: PressButton(
                    semanticLabel: 'Use my location',
                    onTap: onUseMyLocation,
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xF20F0F11),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x33FFFFFF)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.my_location_rounded,
                            color: AppColors.textPrimary,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'My location',
                            style: theme.labelLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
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
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            children: [
              Icon(
                resolving ? Icons.sync_rounded : Icons.place_rounded,
                color: resolving ? AppColors.textFaint : AppColors.accent,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  resolving
                      ? 'Finding the address…'
                      : address.isEmpty
                      ? '${pinned.latitude.toStringAsFixed(5)}, '
                            '${pinned.longitude.toStringAsFixed(5)}'
                      : address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Text(
              'Spot details',
              style: theme.titleMedium?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Divider(color: AppColors.hairline)),
          ],
        ),
        SpotDetailsForm(
          controller: draft,
          initialName: draft.name,
          initialCity: draft.city,
          cityEditable: cityEditable,
          submitting: submitting,
          onPublish: onPublish,
          showPublishButton: false,
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              AppMotion.slideUp(const LegalScreen(doc: LegalDoc.guidelines)),
            ),
            child: const Text(
              'By publishing you agree to our Community Guidelines',
              style: TextStyle(color: AppColors.textFaint, fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }
}
