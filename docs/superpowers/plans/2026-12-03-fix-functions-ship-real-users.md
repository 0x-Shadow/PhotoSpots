# Fix the Functions (map lag, photo location, preview/360, real-user readiness) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make PhotoSpot actually work for real users — a map that does not lag, a publish flow that reliably reads where a photo was taken, a full-screen photo preview with a real 360° viewer, and a wired backend — before any UI restyling.

**Architecture:** Keep the existing layering (`screens/` → `state/` → `data/` → `services/`). Fixes are: (a) give `AppState` a stable, versioned spot list so `MapScreen`'s memoization and marker list actually hit; (b) diagnose the EXIF→pin flow on a real device before changing it; (c) add two new self-contained units — `services/image_dimensions.dart` (panorama detection) and `screens/photo_viewer_screen.dart` (preview + 360) — and wire them into the detail gallery; (d) make the Supabase backend real end to end with keys supplied from a git-ignored file.

**Tech Stack:** Flutter 3.47.7 / Dart 3.13, `flutter_map 8.3.2`, `provider`, `supabase_flutter`, optional `panorama_viewer ^3.0.0` (Apache-2.0, Android/iOS) for true spherical rendering with a dependency-free fallback.

**Spec:** `PRODUCT.md` (v1 loop, free-stack constraint, Apple-level restraint bar), `README.md` (backend setup, permissions).

## Global Constraints

- Free stack only: no paid map, image, or API service (`PRODUCT.md:36`).
- `flutter analyze` must stay clean and `flutter test` must stay green (102 tests today) after every task.
- No fake content ever ships: `UnconfiguredSpotRepository` throws instead of serving seed data (`test/no_fake_data_test.dart`). Do not reintroduce `MockSpotRepository` as a production fallback.
- Photo EXIF (serial numbers, exact GPS, timestamps) must still be stripped before upload — `compressForUpload` keeps doing that; detection happens on the original bytes *before* compression.
- Existing copy rules: tap targets ≥44px, dark "night atlas" tokens in `lib/theme/`.
- UI/aesthetic changes are out of scope for this plan — functions only, UI is the next plan.

## Review Focus

1. **Map pan/zoom after the fix** — the memo must actually hit: `_visible()` must not re-sort on every camera frame. Test: `test/map_performance_test.dart` asserts the pipeline result is `identical` across two `build`s when nothing changed.
2. **Photo with no EXIF GPS** (screenshots, WhatsApp-forwarded, edited images) — must never silently land on the wrong pin; it must say so and offer manual placement. Test: pick-flow unit test asserting `photoLocation == null` leaves `_pinned` untouched and surfaces a "no GPS" state.
3. **Photo with EXIF GPS** — pin must move to the photo coordinates even though the map widget is not laid out yet (the `_mapReadyForPin` race). Test: widget test that picks a GPS JPEG at step 0, advances, and asserts the map's camera center equals the photo coordinates.
4. **Panorama mis-detection** — a normal 16:9 landscape photo must not open the 360 viewer, and a true 2:1 equirectangular must. Test: dimension-reader unit tests over JPEG/PNG/WebP fixtures plus a boundary case at ratio 1.75.
5. **Backend outage / missing keys** — screens must show the error state with a retry, never a spinner forever and never a blank map. Test: `UnconfiguredSpotRepository` driven through `AppState.load()` asserting `state.error != null` and `state.loading == false`.

---

### Task 0: Reproduce the photo-location failure on a device

**Files:**
- Create: `test/fixtures/gps_sample.jpg` (generated, git-ignored if large — generated at run time instead, see steps)
- Test: `docs/superpowers/plans/notes-2026-12-03-diagnosis.md` (findings, created by this task)

**Interfaces:**
- Consumes: an booted Android emulator (`adb devices` shows a device; one already exists: `Medium_Phone_API_37.0`).
- Produces: a written diagnosis naming the exact failing line(s) in `lib/screens/submit_screen.dart` / `lib/services/photo_metadata.dart`, or a statement that the flow works and the complaint is really the missing backend (Task 1).

- [ ] **Step 1: Build and install a debug APK on the emulator**

Run: `flutter build apk --debug && adb install -r build/app/outputs/flutter-apk/app-debug.apk`
Expected: install succeeds.

- [ ] **Step 2: Put a GPS-tagged photo in the emulator gallery**

Generate it with the existing fixture logic (see `test/photo_metadata_test.dart:_jpegWithGps`): write a throwaway script under `tool/` that emits `38.7223,-9.1393` JPEG bytes to `/tmp/opencode/gps.jpg`, then `adb push /tmp/opencode/gps.jpg /sdcard/Pictures/ && adb shell "am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/gps.jpg"`.
Expected: `adb shell content query --uri content://media/external/images/media` lists the file.

- [ ] **Step 3: Walk the publish flow and capture evidence**

Launch the app, open Share → Gallery → pick `gps.jpg`, then continue to **Pin & Details**. Capture with `adb exec-out screencap -p > /tmp/opencode/step1.png` and `step2.png`, and `adb logcat -d | grep -iE "flutter|exif|gps"` to a file.
Expected: three artifacts showing (a) whether the "GPS detected" badge appears, (b) whether the map center equals the photo coordinates, (c) whether the reverse-geocoded address resolved.

- [ ] **Step 4: Write the diagnosis**

Record in `docs/superpowers/plans/notes-2026-12-03-diagnosis.md`: what worked, what did not, and the file:line of each confirmed defect. If the flow is fine, say so explicitly and name the real cause (backend missing → Task 1).
Expected: file exists and names at least one concrete defect or clears the flow.

---

### Task 1: Real backend wiring (Supabase) — human-assisted

**Files:**
- Create: `env.json` (git-ignored), add `env.json` to `.gitignore`
- Modify: `README.md` (document `--dart-define-from-file=env.json`), `.github/workflows/release.yml` (fail loudly when secrets are missing instead of shipping a demo), `.github/workflows/ci.yml` (unchanged unless build needs keys)

**Interfaces:**
- Consumes: the Supabase project the human partner creates (URL + publishable anon key), `supabase_setup.sql`.
- Produces: `AppInfo.backendConfigured == true` in every local build and in CI, so `SupabaseSpotRepository` is the active repository.

- [ ] **Step 1: Human partner creates the project (use `question` to collect the URL + key when blocked)**

Instructions to send verbatim: create a free Supabase project → SQL editor → paste all of `supabase_setup.sql` → run (idempotent) → Authentication → Providers → enable **Anonymous sign-ins** → Storage → create public bucket `photos` → Project Settings → API → copy the Project URL and the `anon` **publishable** key.
Expected: both values in hand.

- [ ] **Step 2: Write `env.json` and ignore it**

Content: `{"SUPABASE_URL":"https://YOUR.supabase.co","SUPABASE_ANON_KEY":"..."}`. Add the exact line `env.json` to `.gitignore`.
Expected: `git status --short` does not list `env.json`.

- [ ] **Step 3: Verify the app talks to the backend**

Run: `flutter build apk --debug --dart-define-from-file=env.json`, install, launch.
Expected: the home/map load real rows (or an honest empty state), and `flutter test` still passes without keys.

- [ ] **Step 4: Make CI refuse to ship a keyless APK**

In `.github/workflows/release.yml`, replace the current `::warning::` for missing `SUPABASE_URL`/`SUPABASE_ANON_KEY` with `echo "::error::..."` + `exit 1`.
Expected: the workflow file contains `::error::` for that condition.

---

### Task 2: Map performance — stop the per-frame work

**Files:**
- Modify: `lib/state/app_state.dart:69-74` (stable list + version), `lib/screens/map_screen.dart:354-403, 493-606, 625, 773`, `lib/screens/root_shell.dart:231, 263-265`, `lib/widgets/map_pin.dart:243-286`
- Test: `test/map_performance_test.dart` (new), `test/map_share_test.dart` / `test/nav_bar_test.dart` (must stay green)

**Interfaces:**
- Consumes: `AppState.spots`, `AppState.referenceLocation`, `AppState.personalizeFeed`.
- Produces: `AppState.spotsVersion` (`int`, bumped whenever `spots` changes) and `AppState.spots` returning a **stable instance** until a change occurs. `MapScreen._visible` keeps its existing signature `List<Spot> _visible(AppState state)`.

- [ ] **Step 1: Write the failing test**

```dart
test('AppState.spots returns a stable instance until data changes', () {
  final state = AppState(MockSpotRepository());
  final a = state.spots;
  expect(identical(a, state.spots), isTrue);
  expect(state.spotsVersion, isA<int>());
  // Derived lists must not force a rebuild of the base list.
  final ignored = state.savedSpots;
  expect(identical(a, state.spots), isTrue);
});
test('spot list identity changes when spots change', () async {
  final state = AppState(MockSpotRepository());
  await state.load();
  final before = state.spots;
  final versionBefore = state.spotsVersion;
  // trigger a real change through an existing public mutation, e.g. save
  await state.toggleSave(before.first.id);
  expect(state.spotsVersion, greaterThan(versionBefore));
  expect(identical(state.spots, before), isFalse);
});
```
(Adjust the mutation call to whatever public API `AppState` exposes for save — read `lib/state/app_state.dart` first.)

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test test/map_performance_test.dart`
Expected: FAIL — `spotsVersion` is not defined.

- [ ] **Step 3: Implement the cached list + version**

In `lib/state/app_state.dart`: add `List<Spot>? _visibleCache;` and `int _spotsVersion = 0;`. `spots` returns `_visibleCache ??= List.unmodifiable(<existing filter>)`. Add `int get spotsVersion => _spotsVersion;`. In `_notify()` set `_visibleCache = null; _spotsVersion++;`. Grep for every direct mutation of `_spots`, `_hiddenSpotIds`, `_blockedUserIds` (`grep -n "_spots\b\|_hiddenSpotIds\|_blockedUserIds" lib/state/app_state.dart`) and call the same invalidation before the existing `_notify()` if a site does not already notify.

- [ ] **Step 4: Run the test**

Run: `flutter test test/map_performance_test.dart`
Expected: PASS.

- [ ] **Step 5: Memoize the marker list in `MapScreen`**

In `lib/screens/map_screen.dart`, extract the `markers: [...]` list (lines ~568-606) into `List<Marker> _markers({required AppState state, required SettingsState settings, required List<Spot> singles, required List<_SpotCluster> clusters})` guarded by fields `_memoMarkers` + `_memoMarkersKey` where the key is `(state.spotsVersion, _zoom bucket, _showPhotoPins, _selectedId, _bufferedBounds, settings.mapPhotoPins, settings.clusterMapPins, state.userLocation != null)` — return the cached instance when the key is unchanged so `MarkerLayer.didUpdateWidget` keeps its projection cache. Change `_visible`'s guard from `identical(_memoSpots, rawSpots)` to `state.spotsVersion == _memoVersion`.

- [ ] **Step 6: Cap photo pins by distance from the camera center**

Inside the marker builder, when `showPhoto` is true, sort `singles` by distance to the current camera center and keep only the nearest 60 for photo rendering (the rest still get a glyph pin). Include the cap in the memo key.

- [ ] **Step 7: One-frame isolation fixes**

`lib/widgets/map_pin.dart`: wrap the `PulsingLocationDot` build subtree in `RepaintBoundary`. `lib/screens/root_shell.dart:263-265`: `sigmaX/sigmaY` 18 → 8. `lib/screens/root_shell.dart:231`: `shouldRepaint` compares `progress`. `lib/screens/map_screen.dart:625`: debounce `_query` by 200 ms (`Timer`, cancel in `dispose`). `lib/screens/map_screen.dart:773`: drop the `_visible(state)` call inside the chip `onTap`.

- [ ] **Step 8: Run the whole suite**

Run: `flutter analyze && flutter test`
Expected: No issues found; all tests pass.

- [ ] **Step 9: Measure before/after on the emulator**

Run the app, pan/zoom the map, and capture `adb logcat -s flutter` frame timings, plus a `flutter run --profile` rasterizer trace if time allows. Record the numbers in the diagnosis notes file.
Expected: notes contain before/after numbers or a clear statement of what was measured.

---

### Task 3: Photo location (EXIF → pin) correctness

**Files:**
- Modify: `lib/screens/submit_screen.dart:96-193` (pick + apply + map-ready race)
- Modify: `lib/services/photo_metadata.dart` only if Task 0 proves a parser defect
- Test: `test/submit_flow_test.dart` (extend), `test/photo_metadata_test.dart` (extend)

**Interfaces:**
- Consumes: `PhotoMetadata.readGps(Uint8List) -> PhotoLocation?`, `MapController`, `GeocodingService.reverse`.
- Produces: unchanged public API — `SubmitScreen(initialStep: 0|1)` and the existing snackbar/copy strings.

- [ ] **Step 1: Write the failing tests**

```dart
testWidgets('a photo with GPS moves the pin and centers the map', (tester) async {
  // pump SubmitScreen(initialStep: 1) with a GPS photo injected
  // (expose a `@visibleForTesting` seam on _SubmitScreenState if needed),
  // expect the map camera center to equal the photo coordinates after pumpAndSettle.
});
testWidgets('a photo without GPS keeps the pin and says so', (tester) async {
  // injected bytes with no EXIF → _pinned unchanged, "No photo GPS" shown.
});
```

- [ ] **Step 2: Run to verify failure**

Run: `flutter test test/submit_flow_test.dart`
Expected: FAIL.

- [ ] **Step 3: Fix the map-ready race**

In `_applyPhotoLocation`, if the map is not ready yet, record `_pendingCenter = point` and apply it in `onMapReady` (alongside the existing `_mapReadyForPin = true`); clear `_pendingCenter` after moving. Also stop `onPositionChanged` from overwriting a photo-GPS pin during a programmatic move by ignoring the first camera event after a programmatic `move`.

- [ ] **Step 4: Make "no GPS" explicit**

When `gps == null` after a pick, show a SnackBar: `No location in this photo — set the pin on the map.` and set `_usingDemoSeed` handling unchanged. Never move `_pinned`.

- [ ] **Step 5: Run the tests**

Run: `flutter test test/submit_flow_test.dart test/photo_metadata_test.dart`
Expected: PASS.

---

### Task 4: Full-screen preview + 360° viewer

**Files:**
- Create: `lib/services/image_dimensions.dart`, `lib/screens/photo_viewer_screen.dart`
- Modify: `lib/models/spot.dart` (`SpotPhoto.isPanorama`), `lib/data/supabase_repository.dart` (read/write the flag), `supabase_setup.sql` (`photos.is_panorama boolean not null default false`, idempotent `alter table ... add column if not exists`), `lib/screens/spot_detail_screen.dart:325-348, 524-540`, `lib/widgets/spot_image.dart` (loading state + cache sizing)
- Modify: `pubspec.yaml` only if the `panorama_viewer` dependency proves buildable (Step 2)
- Test: `test/image_dimensions_test.dart`, `test/photo_viewer_test.dart`

**Interfaces:**
- Consumes: `SpotPhoto { id, url, caption, uploadedBy, takenAt, bytes, isPanorama }`, `SpotImage`.
- Produces:
  - `ImageDimensions? readImageDimensions(Uint8List bytes)` → `{width, height}` or `null`.
  - `bool isLikelyPanorama(ImageDimensions? d)` → `width/height >= 1.8 && width >= 1400`.
  - `class PhotoViewerScreen extends StatelessWidget` with `const PhotoViewerScreen({required this.photos, required this.initialIndex, this.heroTag})`, `photos` being `List<SpotPhoto>`.

- [ ] **Step 1: Write failing unit tests for the dimension reader**

JPEG (SOF0), PNG (IHDR), WebP (VP8X/VP8L), a truncated buffer (→ `null`), and the ratio boundary: `3200×1600` → true, `1920×1080` → false, `1750×1000` (ratio 1.75) → false.

- [ ] **Step 2: Run to verify failure**

Run: `flutter test test/image_dimensions_test.dart`
Expected: FAIL (file does not exist).

- [ ] **Step 3: Implement `lib/services/image_dimensions.dart`**

Pure Dart: JPEG walks markers to SOF0/1/2 (0xC0-0xCF except C4/C8/CC) reading big-endian height/width; PNG reads IHDR bytes 16-24; WebP reads VP8X (14-byte canvas size) or VP8/VP8L frame header; everything else returns `null`. `isLikelyPanorama` implements the exact predicate in Interfaces.

- [ ] **Step 4: Run the tests**

Run: `flutter test test/image_dimensions_test.dart`
Expected: PASS.

- [ ] **Step 5: Decide the 360 renderer by building it**

Run: `flutter pub add panorama_viewer` then `flutter build apk --debug`.
If the build succeeds, keep it and use `PanoramaViewer(child: Image.memory(...))` for panorama photos. If it fails (Kotlin/AGP or `flutter_cube` incompatibility), `flutter pub remove panorama_viewer` and implement the fallback in Step 6. Record which path was taken.

- [ ] **Step 6: (fallback only) Build the dependency-free wrap viewer**

In `lib/screens/photo_viewer_screen.dart`, a `_WrapPanoramaViewer` widget: a clipped viewport showing two side-by-side copies of the equirectangular image inside a `Transform` driven by a `GestureDetector` (horizontal drag wraps modulo the scaled image width, vertical drag clamped to the image, pinch scales 1×–4×). This gives a real 360° look-around with zero dependencies.

- [ ] **Step 7: Write the failing widget test**

```dart
testWidgets('tapping a gallery photo opens the full-screen viewer', ...);
testWidgets('a panorama photo opens in 360 mode and shows the badge', ...);
testWidgets('the viewer closes on the close button', ...);
```

- [ ] **Step 8: Implement `PhotoViewerScreen` and wire it up**

Black `Scaffold`, `Hero` tag `photo-<id>`, `PageView.builder` over `photos`, `InteractiveViewer(minScale: 1, maxScale: 5)` for normal photos with double-tap-to-2×, `_WrapPanoramaViewer`/`PanoramaViewer` when `photo.isPanorama`, close button (44px) and `1/n` indicator. In `spot_detail_screen.dart`, wrap the gallery `SpotImage` (line ~533) and the thumbnails (line ~348) in `GestureDetector(onTap: ...)` that pushes it. In `submit_screen.dart`, compute `isLikelyPanorama(readImageDimensions(originalBytes))` before `compressForUpload` and pass it through `app.submitSpot(...)` → repository insert/update. For photos arriving with `bytes == null` (Supabase URL), the flag comes from the DB column.

- [ ] **Step 9: Run everything**

Run: `flutter analyze && flutter test`
Expected: No issues; all tests pass.

---

### Task 5: Real-user readiness pass

**Files:**
- Modify: `lib/widgets/spot_image.dart` (loading state, default `cacheWidth`), `lib/screens/spot_detail_screen.dart:82` (no state mutation in build), `lib/data/supabase_repository.dart:574-584` (stop silently dropping photos), `lib/state/app_state.dart` (load error surface), `lib/screens/root_shell.dart` / `lib/widgets/state_views.dart` only as needed to surface `state.error`
- Test: `test/hardening_test.dart` (extend), new `test/readiness_test.dart`

**Interfaces:**
- Consumes: `SpotRepository` implementations, `ErrorView`/`EmptyView` in `lib/widgets/state_views.dart`.
- Produces: unchanged public APIs; `SpotImage` gains a `loadingBuilder`-driven shimmer/placeholder and a default `cacheWidth` of 1024 when none is supplied.

- [ ] **Step 1: Write the failing tests**

```dart
test('AppState surfaces the UnconfiguredSpotRepository error instead of hanging', ...);
testWidgets('network photos show a placeholder while loading, not a blank box', ...);
testWidgets('detail screen with zero photos does not throw', ...);
```

- [ ] **Step 2: Run to verify failure**

Run: `flutter test test/readiness_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement the fixes**

`SpotImage`: add `loadingBuilder` (dim `AppColors.surfaceElevated` + 16px spinner), default `cacheWidth: 1024` when `width`/`cacheWidth` are both null, keep the existing `errorBuilder`. `supabase_repository.dart`: replace the silent `isSafeHttpsUrl` filter with a filter that keeps the row and logs via `debugPrint`, so a bad row degrades to the placeholder rather than vanishing. `spot_detail_screen.dart:82`: move `_photoIndex` clamping into `didUpdateWidget`. Verify every screen consuming `state.error` renders `ErrorView` with a working retry.

- [ ] **Step 4: Run the suite and the app**

Run: `flutter analyze && flutter test`, then build and install the debug APK with `--dart-define-from-file=env.json`, and walk the core loop on the emulator: browse → open spot → preview photo → save → publish a spot with a GPS photo → confirm it appears on the map from a second install (fresh app data).
Expected: all steps succeed; record any failure as a new finding.

- [ ] **Step 5: Commit**

`git add -A && git commit -m "fix: map performance, photo location, photo viewer and backend readiness"`

---

## Deferred (next plan, explicitly after these)

UI/aesthetic pass: the user asked for UI last. Nothing in this plan restyles anything beyond making the gallery letterbox panoramas (`BoxFit.contain`) and adding a viewer chrome, both of which are function.
