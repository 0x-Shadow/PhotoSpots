# Diagnosis notes — photo location fails on a real device (Task 0)

Date: 2026-12-03 · Branch: `fix/functions-pass` · Device: `emulator-5554`,
AVD `Medium_Phone_API_37.0` (Android 17 / API 37, 1080×2400 @ 420dpi).

## Method and setup (test-only, no app source changed)

1. Built the debug APK: `flutter build apk --debug` → `✓ Built build/app/outputs/flutter-apk/app-debug.apk`.
   The AVD contained an older install with a higher version code, so
   `adb install -r` first failed with `INSTALL_FAILED_VERSION_DOWNGRADE`
   (APK is `1.0.16` / code 16, installed app was code 29); `adb uninstall
   com.photospot.photospot` before install fixed it. The app also shows an
   update snackbar offering release `1.0.31`.
2. Wrote `tool/generate_gps_jpeg.dart` (committed tooling) which inserts a
   little-endian EXIF GPS APP1 segment into a real repo JPEG
   (`assets/images/home_hero.jpg`) so Android can decode it. Generated
   `/tmp/opencode/gps.jpg` (54,931 bytes). Verified with Pillow:
   `GPSLatitudeRef=N, GPSLatitude=(38,43,20.28)`,
   `GPSLongitudeRef=W, GPSLongitude=(9,8,21.48)` → **38.7223, -9.1393**.
   Pushed to `/sdcard/Pictures/gps.jpg` and media-scanned; MediaStore lists
   `_id=53, _display_name=gps.jpg, _data=/storage/emulated/0/Pictures/gps.jpg`.
3. The emulator was **not** actually running at task start (contrary to the
   task note), so I booted the AVD myself. The harness kills background
   commands at their timeout, so each device session booted the AVD, did the
   work, then shut it down.
4. **Critical setup for reachability:** with no Supabase keys the app opens
   straight into the full-screen error view (`root_shell.dart:133-144`) —
   there is no nav bar and no publishing FAB. To reach the publish flow I
   seeded one offline saved-spot cache entry into the app's real
   SharedPreferences file (`shared_prefs/FlutterSharedPreferences.xml`, key
   `flutter.saved_spots_cache_v1`) via `adb shell run-as`. This exercises the
   existing offline fallback at `app_state.dart:311-322`; it is device test
   data only, not an app change and not a committed binary.
5. UI navigation: FAB ("Add a spot") → photo studio → "Gallery" → system
   photo picker → first thumbnail (the pushed `gps.jpg`) → "Done". I also
   granted `ACCESS_MEDIA_LOCATION` with `pm grant` as a control experiment;
   it made no difference (see Finding 1).

## Evidence artifacts (all under `/tmp/opencode/`, not committed)

| Artifact | What it shows |
| --- | --- |
| `gps.jpg` | Source photo with real EXIF GPS 38.7223, -9.1393 |
| `home.png`, `studio.png` (session A) | Error view blocks all navigation/FAB before cache seeding |
| `home-seeded.png`, `studio2.png`, `home-seeded.xml`, `studio.xml` | Normal shell + FAB, photo studio step 0, accessibility labels |
| `picker.png`, `picker.xml` | Android photo picker; first thumbnail is the 7:25 PM `gps.jpg` |
| `after-thumb.png`, `after.xml` | Selection and "Done" button confirmed |
| `step2.png`, `step2.xml` | After picking GPS photo: **"No photo GPS · drag map or search below"**, pin at `38.71280, -9.13930`, raw coordinate text, demo-area notice |
| `step2-address.png`, `step2-address.xml` | Same screen after waiting — address never resolves on its own |
| `picked-53.jpg` / `picked-gps-redacted.jpg` | Bytes the app actually read from the picker: same 54,931-byte JPEG, but GPS rationals zeroed |
| `step2-gps-permission.png/xml`, `step2-gps-address.png/xml`, `picked-after-grant.jpg` | Control run with `ACCESS_MEDIA_LOCATION` granted: GPS still zeroed |
| `logcat-gps-flow.txt`, `logcat-sessionG.txt` | Picker config `locationMetadataAccessRequested=false`, `PICKER_LOCATION_METADATA_ENABLED=false`, `PICKER_TRANSCODING_ENABLED=true` |
| `nogps.jpg`, `nogps-step2.png/xml` | Explicit no-GPS photo: same inline "No photo GPS" status, demo pin, no snackbar |
| `nogps-after-drag.png/xml` | After dragging map: reverse geocode **works** — "8, Travessa dos Inglesinhos, Bairro Alto, Misericórdia, Lisboa, 1200-383, Portugal" |
| `logcat-nogps.txt` | Logcat for the no-GPS + drag run |
| `flutter-build.log`, `emulator.log` | Build and AVD logs |

Byte-level proof of redaction (source vs. what the app received):

```
offset 0x30 (GPSLatitudeRef ASCII value):
  source:    4e 00 00 00  -> 'N'
  app cache: 00 00 00 00  -> NUL

offset 0x5c (GPSLatitude degrees numerator/denominator):
  source:    d8 0e 00 00 64 00 00 00  -> 3800/100 = 38 degrees
  app cache: 00 00 00 00 00 00 00 00  -> 0/0 (invalid -> parser returns null)
```

20 bytes differ, all of them GPS rationals/refs; image dimensions and length
are identical. Pillow reports the cached file's GPS as `'\0'` refs and `nan`
rationals.

## Verdicts on the four questions

1. **"GPS detected" badge — NO.** It never appeared. Two independent causes:
   (a) GPS was stripped from the bytes, so `gps == null`;
   (b) even when GPS is read, the badge only exists in step 0
   (`submit_screen.dart:621-654`) while picking immediately jumps to step 1
   (`submit_screen.dart:113`) — so the badge is unreachable through the UI.
2. **Step-2 map centred on the photo coordinates — NO on device.** The map
   stayed on the demo pin `38.71280, -9.13930`. This is a *consequence* of the
   GPS redaction, not proof of a map-centering bug. Code inspection shows the
   normal path would center correctly because `initialCenter: pinned`
   (`submit_screen.dart:1029`) is built after `_applyPhotoLocation` set
   `_pinned` (`submit_screen.dart:142`); the separate `_mapReadyForPin` race
   below is real but not reproduced here.
3. **Reverse-geocoded address — WORKS when invoked.** Dragging the map
   (`onCenterChanged` → `_resolveAddress`, `submit_screen.dart:157-193`)
   resolved a full Lisboa address. On the GPS-pick path `_resolveAddress` was
   never invoked (no GPS → no call at `submit_screen.dart:154`), so the raw
   coordinates stayed on screen. No geocoder defect found.
4. **Photo with no GPS — what the user sees.** No warning snackbar; app
   silently advances to Pin & Details, shows a small inline line "No photo
   GPS · drag map or search below" (`submit_screen.dart:882-889`), the notice
   "No saved location yet — showing the demo area."
   (`submit_screen.dart:903-922`), and the raw demo coordinates. The pin is
   left at the demo fallback and nothing marks the spot as un-located beyond
   that small text.

## Confirmed defects (exact file:line)

1. **`lib/screens/submit_screen.dart:102-105` — primary root cause.** The app
   asks `ImagePicker` for `requestFullMetadata: true`, which is an iOS-only
   no-op on Android. `image_picker_android 0.8.13+25` sends plain
   `ACTION_PICK_IMAGES` with no location-metadata request. On API 37 the
   system photo picker therefore zeroes EXIF GPS before returning the bytes
   (`locationMetadataAccessRequested=false` in logcat). Declaring
   `ACCESS_MEDIA_LOCATION` in `AndroidManifest.xml:8` is not enough: the app
   never requests it at runtime nor reads the original via
   `MediaStore.setRequireOriginal`. Granting the permission by hand did not
   change the result. Fix must obtain unredacted bytes (or surface the
   inability to do so) rather than trusting `requestFullMetadata`.
2. **`lib/screens/submit_screen.dart:113` — GPS badge not shown right after a
   pick (observation, not a confirmed defect).** `setState` sets `_step = 1` in
   the same pick callback, so step 0 (where the "GPS detected" badge renders,
   `submit_screen.dart:621-654`) is skipped immediately after a successful pick.
   The badge *is* reachable — Back (`submit_screen.dart:310-312`) and the
   "Change" button (`submit_screen.dart:493`) both return to step 0 — but in
   this reproduction it never rendered at all, because GPS never reached the
   app (defect 1). Whether skipping step 0 is desirable UX is a Task 3 call.
3. **`lib/screens/submit_screen.dart:115-124` — no explicit no-GPS feedback.**
   The SnackBar is only shown when `gps != null`; when `gps == null` the user
   gets no snackbar and no "set the pin manually" message, only the small
   inline text at `submit_screen.dart:882-889`. The pin also keeps the demo
   seed (`submit_screen.dart:81`, `submit_screen.dart:62`) without being
   flagged as unverified beyond that text.
4. **`lib/screens/submit_screen.dart:148-153` — map-ready race (code-level,
   not reproduced here).** `_applyPhotoLocation` schedules a one-shot
   `PostFrameCallback` that returns early when `_mapReadyForPin` is false
   (the `onMapReady` flag set at `submit_screen.dart:505`), and records no
   pending center. If the map is already mounted when GPS arrives, the
   programmatic `move` is silently lost. In the observed normal flow the map
   is built afterwards, so `initialCenter: pinned` (`submit_screen.dart:1029`)
   masks this; it is still a defect for injected/re-picked GPS and for the
   plan's widget-test scenario.
5. **`lib/screens/root_shell.dart:133-144` — publish flow is unreachable with
   no backend.** When `state.error != null && state.spots.isEmpty` the whole
   shell is replaced by the error view; the FAB/nav bar are not built
   (`root_shell.dart:194-197`). This contradicts the Task 0 context claim
   that publishing is still reachable in local-only mode because
   `AuthState.canContribute` is true — the error gate comes before any
   contributor check. Confirmed by `home.png`/`studio.png` before seeding the
   offline cache. Relevant to Task 1/Task 5's error-surface work.

## What worked (do not "fix" these)

- **`lib/services/photo_metadata.dart:51-79, 86-119, 207-231`** — the EXIF
  parser is correct. `flutter test test/photo_metadata_test.dart
  test/submit_flow_test.dart` → 8/8 pass; the generated 38.7223/-9.1393
  fixture parses correctly on the host. The redacted file returns `null`
  because `_rational` rejects a 0 denominator (`photo_metadata.dart:312`).
  No parser change is warranted by this reproduction.
- **`lib/services/geocoding.dart:211-273`** — Photon/Nominatim reverse
  geocoding works on the device; full address resolved after a map drag.
- **`lib/state/app_state.dart:311-322`** — offline saved-spot cache fallback
  works as designed (used here only as test setup).
- **`lib/screens/submit_screen.dart:157-168, 170-193`** — pin dragging →
  reversed address → form city/name update all work; no map-jank or wrong-pin
  behavior observed after a manual drag.
- `submit_screen.dart:882-889` does honestly say "No photo GPS" once the app
  has concluded there is no GPS; the problem is that it concludes so for a
  photo that *does* have GPS.

## Concerns / limits of this diagnosis

- The step-2 map-centering and "GPS detected" badge could not be exercised
  with *real* GPS bytes through the system picker, because Android redacts
  them before the app sees them (Finding 1). Their status above is code-level
  inference, explicitly marked as such.
- Device test setup was invasive in two ways: seeding SharedPreferences via
  `run-as`, and granting `ACCESS_MEDIA_LOCATION`. Both are documented above;
  neither changes app source. The flow with an unseeded device still cannot
  be walked at all (Finding 5).
- The emulator had to be launched by this task; several early attempts died
  when their tool call timed out. All artifacts above come from the sessions
  that completed successfully.

## Task 2 map performance measurements

Two measurement approaches were attempted: an on-device frame probe, and a
deterministic in-process benchmark of the exact rebuild path that was fixed.

### On-device attempt (blocked by emulator instability)

Steps actually performed: built `before` (HEAD, `aa1f2ac`) and `after` (working
tree) debug APKs with `--dart-define-from-file=env.json`, each with a temporary
`SchedulerBinding.addTimingsCallback` probe that `debugPrint`ed a
`FRAME_PROBE median/p95/max` summary every 120 frames. The probe was installed
on `emulator-5554` (`Medium_Phone_API_37.0`), the app was launched, the
onboarding/update sheets were dismissed, the **Map** tab was opened (verified
by screenshot `/tmp/opencode/task2-before-map.png` in an earlier run), and
pan/zoom gestures were sent with `adb shell input swipe` / `input tap`. Host-side
`adb logcat -s flutter` was streamed continuously so evidence would survive an
emulator death.

Result: the emulator repeatedly died with
`gfxstream ... gles_v30_imp.cpp:glWaitSync:552 error 0x501` as soon as the map
with live Supabase photo pins rendered (with `-gpu auto`, `-gpu off`,
`-gpu swiftshader`, and `-feature -Gfxstream`; boot itself succeeded in ~20–98
s each time). `adb devices` then showed no device and only startup lines were
captured:

```
12-03 20:37:38.227 I flutter : Using the Impeller rendering backend (OpenGLES).
12-03 20:37:38.336 I flutter : The Dart VM service is listening on ...
12-03 20:37:38.886 I flutter : supabase.supabase_flutter: INFO: Supabase init completed
```

No `FRAME_PROBE` line survived a crash, so **no trustworthy device frame-time
numbers could be recorded**. The temporary probe was reverted from both trees
and no instrumentation was committed. The device logs are at
`/tmp/opencode/task2-device-before.log` and the earlier
`/tmp/opencode/task2-before-flutter.log`.

### Deterministic rebuild benchmark (numbers recorded)

Because the device path is unstable in this environment, the same code path
was measured in-process. A temporary widget test pumped `MapScreen` with a
600-spot in-memory repository (identical in both trees), then performed 150
`appState.notifyListeners(); await tester.pump();` cycles and timed them with a
real `Stopwatch`. This is precisely the path the fix targets: each rebuild used
to allocate a fresh `state.spots` list, so `_visible()` re-filtered and
re-ranked all 600 spots (and rebuilt 600 markers) every cycle.

| Build | 150 rebuilds (ms), 3 runs | Median | Per rebuild |
| --- | --- | --- | --- |
| Before (HEAD `aa1f2ac`) | 4020, 4111, 3990 | 4020 | ~26.8 ms |
| After (this task) | 1736, 1706, 1755 | 1736 | ~11.6 ms |

Improvement: **~57% less time per rebuild** (~2.3x faster) with an identical
600-spot catalog. The benchmark test and probe were temporary and were removed
before the commit; `flutter analyze` and the full `flutter test` suite were
re-run on the final tree.

Caveat: this measures rebuild/filter/rank/marker-construction work, not GPU
rasterization. The device rasterizer trace (`flutter run --profile`) was not
obtainable because the AVD could not keep the map screen alive.
