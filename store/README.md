# Play Store listing

Everything here is ready to upload. No store keys or account details live in the
repository.

## Assets

| File | Play requirement | Size |
| --- | --- | --- |
| `icon-512.png` | App icon, 512 × 512, 32-bit PNG | 512 × 512 |
| `feature-graphic.png` | Feature graphic, 1024 × 500, no transparency | 1024 × 500 |

Regenerate both from the app's own artwork with:

```sh
python tool/make_store_assets.py
```

Phone screenshots still have to be taken from a real device (Play requires at
least two, 320–3840 px on the long edge). Take them from the release build, not
from a mockup.

## Listing copy

**Title (30 chars):** PhotoSpot — Lisbon map

**Short description (80 chars):**
A community map of photo spots, with the hour, the light and the exact pin.

**Full description:**

> PhotoSpot is a map of places worth standing still for.
>
> Every pin carries a photograph, the hour it works, and the note that actually
> helps: where to stand, what to bring, when the wall drops into shade. Browse
> without an account. Save the spots you want. Publish the ones only you know.
>
> **Find the light**
> Sort by distance, rating or what you saved. Filter by golden hour, street,
> tiles, architecture or night.
>
> **Publish in one page**
> Pick a photo, and the app reads the location and time out of the file. Adjust
> the pin on the map, add what makes the place work, and publish.
>
> **Built for the field**
> Dark map tiles for night use, offline-tolerant screens, no ads, no feed, no
> tracking. Saved spots stay on your phone.
>
> Lisbon for now. Free, and open source at
> github.com/0x-Shadow/PhotoSpots.

**Category:** Travel & Local · **Tags:** photography, map, travel

## Data safety answers

- **Data collected:** email (account), name/handle/avatar (optional), photos
  (only the ones the user publishes), approximate location (only the pin of a
  published spot), app activity (saves, ratings, comments, views).
- **Purpose:** app functionality and account management. No advertising, no
  analytics, no data sold.
- **Encrypted in transit:** yes. **User can request deletion:** yes, in the app
  and at `/delete-account.html`.
- **Data deletion URL:** `https://0x-shadow.github.io/PhotoSpots/delete-account.html`
- **Privacy policy URL:** `https://0x-shadow.github.io/PhotoSpots/privacy.html`

## Build the upload file (AAB)

Play takes an app bundle, not an APK. Build it with your own upload key — this
repository never stores it:

```sh
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=... \
  --dart-define=UPDATE_CHECK=false
```

The Play build must not carry the sideload updater. `ENABLE_SELF_UPDATE` stays
`false` (the default), so the manifest does not request
`REQUEST_INSTALL_PACKAGES` and no launch prompt points at GitHub. Pass
`UPDATE_CHECK=false` to hide the update check in Settings too.

`ANDROID_KEYSTORE_*` secrets are only for the GitHub APK channel. For Play, use
Play App Signing and upload the bundle signed with your upload key.

## Before the first upload

1. Check `version:` in `pubspec.yaml` and `defaultValue` in
   `lib/app_info.dart` agree. Play rejects a version code that was already used.
2. Confirm `flutter analyze` and `flutter test` pass.
3. Confirm the privacy policy, terms and deletion pages are live on Pages.
4. Take phone screenshots from the signed build and upload them with the icon
   and feature graphic above.
