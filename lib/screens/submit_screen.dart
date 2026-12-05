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
import '../state/auth_state.dart';
import '../state/location_outcome.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/location_prompt.dart';
import '../widgets/map_pin.dart';
import '../widgets/photo_360_viewer.dart';
import '../widgets/spot_details_form.dart';
import 'auth_screen.dart';
import 'legal_screen.dart';

/// Where the pin came from — the single most important thing this screen has
/// to tell the user, because it decides whether they have to move the map.
enum _LocationSource { none, photo, device, map }

/// One page, top to bottom: photos, then where it is, then the details.
///
/// There used to be two steps, which meant the person had to finish one screen
/// before they could see whether the pin had even been found. The whole job is
/// one short scroll now, and the only thing pinned to the bottom is the action
/// that publishes.
class SubmitScreen extends StatefulWidget {
  const SubmitScreen({super.key, this.initialStep = 0});

  /// Kept for callers that used to open the composer at a step. The composer
  /// no longer has steps, so this is ignored.
  final int initialStep;

  static LatLng initialPin(AppState state, {LatLng? mapCenter}) {
    if (state.hasCachedFix) return state.referenceLocation;
    return mapCenter ?? AppState.fallbackCenter;
  }

  @override
  State<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends State<SubmitScreen> {
  bool _usingDemoSeed = false;

  final _draft = SpotDraftController();
  final _geocoder = const GeocodingService();
  final _searchController = TextEditingController();
  final _mapController = MapController();

  Timer? _searchTimer;
  Timer? _reverseTimer;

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
  bool _picking = false;
  bool _mapReadyForPin = false;
  LatLng? _pendingCenter;
  LatLng? _suppressCenterAt;
  bool _streetFallback = false;
  bool _submitting = false;
  List<PlaceSuggestion> _suggestions = const [];
  _LocationSource _source = _LocationSource.none;

  Uint8List? get _coverBytes =>
      _photoBytesList.isEmpty ? null : _photoBytesList[_coverIndex];

  PhotoLocation? get _coverLocation =>
      _photoLocations.isEmpty ? null : _photoLocations[_coverIndex];

  bool get _coverIs360 =>
      _is360List.isNotEmpty &&
      _coverIndex >= 0 &&
      _coverIndex < _is360List.length &&
      _is360List[_coverIndex];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      setState(() {
        _pinned = SubmitScreen.initialPin(state);
        _usingDemoSeed = !state.hasCachedFix;
        _source = _usingDemoSeed
            ? _LocationSource.none
            : _LocationSource.device;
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

  Future<List<PickedPhoto>> _readPickedPhotos(ImageSource source) async {
    if (source == ImageSource.camera) {
      final image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        requestFullMetadata: true,
      );
      if (image == null) return const [];
      return [PickedPhoto(bytes: await image.readAsBytes())];
    }

    // Prefer the native Android picker, which reads unredacted original bytes
    // (and MediaStore's coordinates) so GPS survives the trip. Fall back to
    // image_picker on iOS and in tests.
    final native = await PhotoPicker.pickPhotos(ImageSource.gallery);
    if (native != null) return native;

    final picked = await ImagePicker().pickMultiImage(
      requestFullMetadata: true,
    );
    final photos = <PickedPhoto>[];
    for (final file in picked) {
      photos.add(PickedPhoto(bytes: await file.readAsBytes()));
    }
    return photos;
  }

  Future<void> _pickPhotos(ImageSource source) async {
    if (_picking) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _picking = true);
    try {
      final picked = await _readPickedPhotos(source);
      if (!mounted) return;
      if (picked.isEmpty) {
        setState(() => _picking = false);
        return;
      }

      final added = <Uint8List>[];
      final locations = <PhotoLocation?>[];
      final addedIs360 = <bool>[];
      PhotoLocation? firstGps;

      for (final photo in picked) {
        // EXIF/XMP first — it is the exact position the camera recorded. The
        // platform's own coordinates are the fallback for a file whose metadata
        // the picker redacted.
        final gps =
            PhotoMetadata.readGps(photo.bytes) ??
            (photo.hasLocation
                ? PhotoLocation(
                    latitude: photo.latitude!,
                    longitude: photo.longitude!,
                  )
                : null);
        final is360 = PhotoFormat.is360Equirectangular(photo.bytes);
        firstGps ??= gps;

        // Keep raw bytes out of public storage, but use safe converted output
        // for both preview and upload. This also handles raw/HEIC originals
        // that the platform image decoder cannot reliably display directly.
        added.add(await compressForUpload(photo.bytes));
        locations.add(gps);
        addedIs360.add(is360);
      }

      if (!mounted) return;
      final wasEmpty = _photoBytesList.isEmpty;
      setState(() {
        _picking = false;
        _photoBytesList.addAll(added);
        _photoLocations.addAll(locations);
        _is360List.addAll(addedIs360);
        if (wasEmpty) _coverIndex = 0;
      });

      if (firstGps != null) {
        _applyLocation(
          LatLng(firstGps.latitude, firstGps.longitude),
          source: _LocationSource.photo,
        );
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Location found in your photo — drag the map to nudge it.',
            ),
          ),
        );
        return;
      }

      // No GPS in the file. The photo was still taken somewhere, and the person
      // is standing at the spot more often than not, so the pin starts at their
      // position instead of the demo area.
      final state = context.read<AppState>();
      if (state.hasCachedFix) {
        _applyLocation(state.referenceLocation, source: _LocationSource.device);
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'No location in that photo — the pin is on your position. '
              'Drag the map if it was taken somewhere else.',
            ),
          ),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'No location in that photo — tap the map or use your location '
              'to place the pin.',
            ),
          ),
        );
      }
    } catch (error, stack) {
      // Never hide the reason: a picker/permission/decoder failure and an
      // unsupported file need different fixes, and the message is the only
      // thing the person holding the phone can act on.
      debugPrint('Photo pick failed ($source): $error\n$stack');
      if (!mounted) return;
      setState(() => _picking = false);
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
    setState(() => _coverIndex = index);
  }

  void _removePhoto(int index) {
    if (index < 0 || index >= _photoBytesList.length) return;
    setState(() {
      final removingCover = _coverIndex == index;
      _photoBytesList.removeAt(index);
      _photoLocations.removeAt(index);
      _is360List.removeAt(index);
      if (_photoBytesList.isEmpty) {
        _coverIndex = 0;
        if (_source == _LocationSource.photo) _source = _LocationSource.none;
        return;
      }
      if (removingCover) {
        _coverIndex = index.clamp(0, _photoBytesList.length - 1);
      } else if (_coverIndex > index) {
        // Keep the same cover photo when an earlier thumbnail shifts it left.
        _coverIndex--;
      }
      _coverIndex = _coverIndex.clamp(0, _photoBytesList.length - 1);
    });
  }

  void _applyLocation(LatLng point, {required _LocationSource source}) {
    setState(() {
      _pinned = point;
      _address = '';
      _resolving = true;
      _usingDemoSeed = false;
      _cityManual = false;
      _source = source;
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
      _source = _LocationSource.map;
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
      _source = _LocationSource.map;
      _draft
        ..city = suggestion.city
        ..name = suggestion.label.split(',').first.trim();
    });
    _movePin(point);
  }

  Future<void> _useMyLocation() async {
    final state = context.read<AppState>();
    final outcome = await runLocationFlow(context, appState: state);
    if (!mounted || outcome != LocationOutcome.granted) return;
    final position = state.userLocation;
    if (position == null) return;
    _applyLocation(
      LatLng(position.latitude, position.longitude),
      source: _LocationSource.device,
    );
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
      final coverBytes = _coverBytes;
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
        photoIs360: _coverIs360,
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();

    // Restrict publishing to real accounts when the backend is active.
    if (!auth.canContribute) {
      return _SignInGate(onClose: () => Navigator.of(context).maybePop());
    }

    final settings = context.watch<SettingsState>();
    final style = _streetFallback
        ? TileSources.street
        : settings.activeMapStyle;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leadingWidth: 64,
        leading: PressButton(
          semanticLabel: 'Close',
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.only(left: 16),
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.hairline, width: 0.8),
            ),
            child: const Icon(
              Icons.close_rounded,
              color: AppColors.textPrimary,
              size: 19,
            ),
          ),
        ),
        title: const Text('New spot'),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: ResponsiveBody(
          maxWidth: 560,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                  children: [
                    if (_usingDemoSeed) const _DemoNotice(),
                    _PhotoSection(
                      coverBytes: _coverBytes,
                      coverIs360: _coverIs360,
                      coverLocation: _coverLocation,
                      photos: _photoBytesList,
                      coverIndex: _coverIndex,
                      picking: _picking,
                      onPick: _pickPhotos,
                      onSetCover: _setCover,
                      onRemove: _removePhoto,
                    ),
                    const SizedBox(height: AppSpace.section),
                    _LocationSection(
                      source: _source,
                      address: _address,
                      pinned: _pinned,
                      resolving: _resolving,
                      searchController: _searchController,
                      searching: _searching,
                      searchFailed: _searchFailed,
                      searchEmpty: _searchEmpty,
                      suggestions: _suggestions,
                      style: style,
                      mapController: _mapController,
                      onSearch: _search,
                      onChoose: _chooseSuggestion,
                      onMapReady: _onMapReady,
                      onCenterChanged: _onCenterChanged,
                      onUseMyLocation: _useMyLocation,
                      onFallback: () {
                        if (!_streetFallback) {
                          setState(() => _streetFallback = true);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpace.section),
                    const _SectionLabel('Details'),
                    const SizedBox(height: AppSpace.md),
                    SpotDetailsForm(
                      controller: _draft,
                      initialName: _draft.name,
                      initialCity: _draft.city,
                      cityEditable: _cityManual,
                      submitting: _submitting,
                      onPublish: _publish,
                      showPublishButton: false,
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          AppMotion.slideUp(
                            const LegalScreen(doc: LegalDoc.guidelines),
                          ),
                        ),
                        child: const Text(
                          'By publishing you agree to our Community Guidelines',
                          style: TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _PublishBar(
                ready: _coverBytes != null && !_submitting,
                submitting: _submitting,
                onPublish: _publish,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quiet status line for a first run, when the pin can only be the demo area.
class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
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
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: AppColors.textFaint,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    );
  }
}

/// Photos first: one big target when there is nothing yet, a cover plus a film
/// strip once there is.
class _PhotoSection extends StatelessWidget {
  const _PhotoSection({
    required this.coverBytes,
    required this.coverIs360,
    required this.coverLocation,
    required this.photos,
    required this.coverIndex,
    required this.picking,
    required this.onPick,
    required this.onSetCover,
    required this.onRemove,
  });

  final Uint8List? coverBytes;
  final bool coverIs360;
  final PhotoLocation? coverLocation;
  final List<Uint8List> photos;
  final int coverIndex;
  final bool picking;
  final ValueChanged<ImageSource> onPick;
  final ValueChanged<int> onSetCover;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final cover = coverBytes;

    if (cover == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PhotoHeading(),
          const SizedBox(height: AppSpace.md),
          PressButton(
            semanticLabel: 'Choose photos',
            onTap: () => onPick(ImageSource.gallery),
            child: Container(
              height: 196,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1A1C21), Color(0xFF101114)],
                ),
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.glassBorder, width: 0.8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (picking)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0x14FFFFFF),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.glassBorder,
                          width: 0.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: AppColors.textPrimary,
                        size: 23,
                      ),
                    ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    picking ? 'Reading your photos…' : 'Add photos',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Location is read on this device, then removed',
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textFaint,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Expanded(
                child: _CapsuleButton(
                  icon: Icons.photo_library_rounded,
                  label: 'Library',
                  onTap: () => onPick(ImageSource.gallery),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: _CapsuleButton(
                  icon: Icons.photo_camera_rounded,
                  label: 'Camera',
                  onTap: () => onPick(ImageSource.camera),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _PhotoHeading(),
        const SizedBox(height: AppSpace.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: SizedBox(
            height: 232,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (coverIs360)
                  Photo360Viewer(image: MemoryImage(cover), height: 232)
                else
                  Image.memory(
                    cover,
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
                      colors: [Color(0x00000000), Color(0x8C000000)],
                      stops: [0.55, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: AppSpace.md,
                  right: AppSpace.md,
                  bottom: AppSpace.md,
                  child: Row(
                    children: [
                      _PhotoChip(
                        icon: coverLocation != null
                            ? Icons.gps_fixed_rounded
                            : Icons.location_off_rounded,
                        label: coverLocation != null
                            ? 'Location in photo'
                            : 'No photo location',
                        tint: coverLocation != null ? AppColors.success : null,
                      ),
                      const Spacer(),
                      if (photos.length > 1)
                        _PhotoChip(
                          icon: Icons.collections_rounded,
                          label: '${photos.length}',
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: photos.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpace.sm),
            itemBuilder: (_, i) {
              if (i == photos.length) {
                return PressButton(
                  semanticLabel: 'Add more photos',
                  onTap: () => onPick(ImageSource.gallery),
                  child: Container(
                    width: 84,
                    decoration: BoxDecoration(
                      color: const Color(0x0FFFFFFF),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: AppColors.glassBorder,
                        width: 0.8,
                      ),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: AppColors.textSecondary,
                      size: 22,
                    ),
                  ),
                );
              }
              final isCover = i == coverIndex;
              return GestureDetector(
                onTap: () => onSetCover(i),
                child: Container(
                  width: 84,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isCover
                          ? AppColors.textPrimary
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md - 2),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(
                          photos[i],
                          fit: BoxFit.cover,
                          cacheWidth: 200,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: AppColors.surfaceElevated,
                          ),
                        ),
                        Positioned(
                          right: 3,
                          top: 3,
                          child: PressButton(
                            semanticLabel: 'Remove photo ${i + 1}',
                            onTap: () => onRemove(i),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(
                                color: Color(0xB3000000),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 14,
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

/// The composer's one headline. It says what the photo is for, not what the
/// screen is called.
class _PhotoHeading extends StatelessWidget {
  const _PhotoHeading();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Show the spot at its best',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 26,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Add one or more. The location is read from the photo on this '
          'device, then stripped before upload.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// A tinted capsule used for the small photo-mode choices.
class _CapsuleButton extends StatelessWidget {
  const _CapsuleButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressButton(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.glassBorder, width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: AppColors.textPrimary),
            const SizedBox(width: 7),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small pill that sits on a photo. Neutral chip styling, one accent when
/// it carries good news (the photo has a position).
class _PhotoChip extends StatelessWidget {
  const _PhotoChip({required this.icon, required this.label, this.tint});

  final IconData icon;
  final String label;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: const Color(0x26FFFFFF), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tint ?? Colors.white, size: 12.5),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Where it is: one card that says how the pin got there, a search field and the
/// map. The status is the point — "found in your photo" and "moved by hand" are
/// the difference between trusting the pin and having to fix it.
class _LocationSection extends StatelessWidget {
  const _LocationSection({
    required this.source,
    required this.address,
    required this.pinned,
    required this.resolving,
    required this.searchController,
    required this.searching,
    required this.searchFailed,
    required this.searchEmpty,
    required this.suggestions,
    required this.style,
    required this.mapController,
    required this.onSearch,
    required this.onChoose,
    required this.onMapReady,
    required this.onCenterChanged,
    required this.onUseMyLocation,
    required this.onFallback,
  });

  final _LocationSource source;
  final String address;
  final LatLng pinned;
  final bool resolving;
  final TextEditingController searchController;
  final bool searching;
  final bool searchFailed;
  final bool searchEmpty;
  final List<PlaceSuggestion> suggestions;
  final MapStyle style;
  final MapController mapController;
  final ValueChanged<String> onSearch;
  final ValueChanged<PlaceSuggestion> onChoose;
  final VoidCallback onMapReady;
  final ValueChanged<LatLng> onCenterChanged;
  final VoidCallback onUseMyLocation;
  final VoidCallback onFallback;

  ({String label, IconData icon, Color? tint}) get _status => switch (source) {
    _LocationSource.photo => (
      label: 'From your photo',
      icon: Icons.gps_fixed_rounded,
      tint: AppColors.success,
    ),
    _LocationSource.device => (
      label: 'Your location',
      icon: Icons.my_location_rounded,
      tint: AppColors.accent,
    ),
    _LocationSource.map => (
      label: 'Set on the map',
      icon: Icons.place_rounded,
      tint: AppColors.textSecondary,
    ),
    _LocationSource.none => (
      label: 'Not set',
      icon: Icons.location_off_rounded,
      tint: AppColors.textFaint,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final status = _status;
    final coords =
        '${pinned.latitude.toStringAsFixed(5)}, ${pinned.longitude.toStringAsFixed(5)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _SectionLabel('Location'),
            const Spacer(),
            Row(
              children: [
                Icon(status.icon, size: 13, color: status.tint),
                const SizedBox(width: 4),
                Text(
                  status.label,
                  style: TextStyle(
                    color: status.tint,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: AppSpace.md,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.hairline, width: 0.8),
          ),
          child: Row(
            children: [
              if (resolving)
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 1.8),
                )
              else
                Icon(status.icon, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  resolving
                      ? 'Finding the address…'
                      : address.isEmpty
                      ? coords
                      : address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        TextField(
          controller: searchController,
          onChanged: onSearch,
          textInputAction: TextInputAction.search,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 14.5),
          decoration: InputDecoration(
            hintText: 'Search a place',
            prefixIcon: const Icon(Icons.search_rounded, size: 19),
            suffixIcon: searching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 15,
                      height: 15,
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
          const SizedBox(height: AppSpace.sm),
          Container(
            constraints: const BoxConstraints(maxHeight: 208),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.hairline, width: 0.8),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: suggestions.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.hairline),
              itemBuilder: (_, i) {
                final suggestion = suggestions[i];
                return PressButton(
                  semanticLabel: suggestion.label,
                  onTap: () => onChoose(suggestion),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                      vertical: AppSpace.md,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          color: AppColors.textSecondary,
                          size: 17,
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Text(
                            suggestion.city.isNotEmpty
                                ? '${suggestion.label} · ${suggestion.city}'
                                : suggestion.label,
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
          const SizedBox(height: AppSpace.sm),
          Text(
            searchFailed
                ? 'Search is unavailable right now. Drag the map to place the pin.'
                : 'No places found. Drag the map to place the pin.',
            style: theme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpace.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: SizedBox(
            height: 212,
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
                      onTap: (_, point) {
                        try {
                          mapController.move(point, mapController.camera.zoom);
                        } catch (_) {}
                      },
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
                  right: AppSpace.md,
                  bottom: AppSpace.md,
                  child: PressButton(
                    semanticLabel: 'Use my location',
                    onTap: onUseMyLocation,
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.glassScrim,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: AppColors.glassBorder,
                          width: 0.8,
                        ),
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
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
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
      ],
    );
  }
}

/// The one pinned action. Publishing is the goal of the screen, so it never
/// scrolls out of reach.
class _PublishBar extends StatelessWidget {
  const _PublishBar({
    required this.ready,
    required this.submitting,
    required this.onPublish,
  });

  final bool ready;
  final bool submitting;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline, width: 0.8)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, AppSpace.md, 20, AppSpace.lg),
        child: PressButton(
          key: const ValueKey('composer_primary'),
          semanticLabel: submitting ? 'Publishing' : 'Share spot',
          enabled: ready,
          onTap: ready ? onPublish : () {},
          child: AnimatedContainer(
            duration: AppMotion.instant,
            curve: AppMotion.easeOut,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ready ? AppColors.action : const Color(0x1AFFFFFF),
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
                    ready ? 'Share spot' : 'Add a photo to share',
                    style: TextStyle(
                      color: ready ? AppColors.onAction : AppColors.textFaint,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The composer for a signed-out visitor: one explanation, one button.
class _SignInGate extends StatelessWidget {
  const _SignInGate({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: onClose,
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
}
