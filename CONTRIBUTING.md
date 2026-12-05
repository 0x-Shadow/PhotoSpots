# Contributing to PhotoSpot

Thanks for considering a contribution. PhotoSpot is a small, opinionated
project and a few rules keep it that way.

## Before you start

- Search existing issues and pull requests before filing a new one.
- For anything larger than a typo or a small fix, open an issue first so the
  approach can be agreed before code is written.
- Security issues: see [SECURITY.md](SECURITY.md) — do **not** open a public
  issue with exploit details or credentials.

## Development setup

```bash
git clone https://github.com/0x-Shadow/PhotoSpots.git
cd PhotoSpots
flutter pub get
flutter test
flutter analyze
```

The app runs in demo mode without backend values. To test against a real
backend, see the "Connect a real community backend" section of the README.

## Working on a change

- Create a branch off `main`: `git checkout -b feat/short-description`.
- Keep commits focused and atomic; write messages in the imperative mood
  ("Add X", "Fix Y"), one or two sentences on *why*.
- Match the existing code style. `flutter analyze` must pass with zero issues
  and `flutter test` must stay green.
- Don't reformat unrelated code in the same change.
- Don't commit secrets, keystores, or `env.json`. The repository ignores them.

## Pull requests

- Fill in the pull request template.
- Link the issue it resolves (`Fixes #123`).
- Add or update tests for behaviour changes.
- Update the README / `docs/` when a feature, flag, or command changes.
- Keep the diff reviewable: under ~400 lines when possible; split otherwise.

## Scope and style

- UI work: keep the dark "night atlas" system — cinematic imagery, deliberate
  motion, strong contrast, 44px+ tap targets, no generic card clutter.
- Web (`site/`): it is intentionally dependency-free (plain HTML/CSS/JS). Do
  not introduce a build step or framework.
- Don't add dependencies that aren't already used without discussion.

## Review and merge

A maintainer reviews every PR. CI (`flutter analyze`, `flutter test`, and a
web build) must be green before merge. Squash-merging is preferred for
single-topic PRs.

## Code of conduct

This project follows the [Contributor Covenant](CODE_OF_CONDUCT.md). By
participating you agree to uphold it.
EOF