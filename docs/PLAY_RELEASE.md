# Google Play launch checklist

The app has a working demo mode. A production release still needs a configured
community backend and verification on real Android devices.

## Before uploading

- [ ] Confirm the production backend is configured and shared publishing,
  comments, saves, reporting and account deletion work with two test accounts.
- [ ] Choose a production map tile service with suitable capacity and terms.
  Public OpenStreetMap tiles are best effort and do not permit offline downloads.
- [ ] Apply the owner-maintained Supabase SQL required by the existing features.
- [ ] Review the photo picker and broad media access declaration before
  submission. Google Play limits broad photo access for apps that can use a
  system picker. Test photo selection and optional location on multiple devices.
- [ ] Confirm community reports are reviewed and that moderation and duplicate
  handling have an owner and a working process.
- [ ] Test saved covers and map data without connectivity. Test real stitched
  DJI and GoPro panoramas, map frame times, light alerts and the widget on devices.
- [ ] Check the public privacy and account deletion pages and verify the support
  inbox receives requests. Review the published statements against the actual
  production services and retention practices.
- [ ] Build an Android App Bundle with the production settings. The Play build
  uses `ENABLE_SELF_UPDATE=false` and `UPDATE_CHECK=false`.
- [ ] Confirm the app bundle targets API 36 or newer for a new app or update.
  The current Flutter SDK defaults to API 36.
- [ ] Track the Flutter build warning for `flutter_image_compress_common`
  before upgrading Flutter. The current build still completes.
- [ ] Verify the production bundle and its version in Play Console before
  submitting it to a test track.

## Play Console

- [ ] Complete the store listing, screenshots, contact details, content rating,
  target audience and app access instructions.
- [ ] Complete Data safety using the actual production behavior, including
  third-party services. Provide the public privacy and account deletion URLs.
- [ ] Run internal testing and the applicable closed test. New personal accounts
  created after November 13, 2023 generally need 12 opted-in testers for 14
  continuous days before applying for production access.
- [ ] Review pre-launch reports and test feedback before requesting production.

## References

- [Target API requirements](https://developer.android.com/google/play/requirements/target-sdk)
- [OpenStreetMap tile usage](https://operations.osmfoundation.org/policies/tiles/)
- [Photo and video access](https://support.google.com/googleplay/android-developer/answer/16935362)
- [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469)
- [Account deletion](https://support.google.com/googleplay/android-developer/answer/13327111)
- [Testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465)
