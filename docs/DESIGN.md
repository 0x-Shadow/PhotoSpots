# PhotoSpot design system

Two modes, one system. Light is cool daylight and dark is ink blue. Both
appearances use the same layouts, component structure and material treatment.
The palette supplies the colors for each appearance.

The rules below borrow from three references the owner asked us to use:
Hallmark (anti-slop gates: no eyebrows or tracked capitals, no invented facts,
no glow washes, contrast floor, reduced motion), Unslop (plain copy, one idea
per screen) and Astryx (semantic tokens, dark mode parity, accessible
controls, consistent component APIs).

## Colour tokens

Every token is a static getter on `AppColors`; the value comes from the active
`AppPalette` (`lib/theme/app_theme.dart`).

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `background` | `#F4F6FB` | `#0B0F17` | page ground |
| `surface` | `#FFFFFF` | `#151B26` | cards |
| `surfaceElevated` | `#FFFFFF` | `#1B2331` | sheets, dialogs |
| `hairline` | 8% ink | 12% white | dividers, card rims |
| `textPrimary` | `#141821` | `#F2F5FA` | headings, values |
| `textSecondary` | `#5B6472` | `#A9B2C1` | body, labels |
| `textFaint` | `#626B79` | `#8E98A8` | captions (AA on ground) |
| `action` | `#1B2230` | `#202836` | strong pill fill |
| `onAction` | `#FFFFFF` | `#F2F5FA` | text on the pill |
| `accent` | `#2865E3` | `#4C8DFF` | one signal per screen |
| `accentSoft` | 12% accent | 15% accent | selected backgrounds |
| `glassScrim` | `#F2FBFCFF` | `#F210151F` | bar and sheet material |
| `glassBorder` | 10% ink | 14% white | glass rim |
| `glassControl` | `#D9FFFFFF` | `#D91A2130` | round controls |
| `star` | `#F2B23E` | `#F5C451` | ratings only |

Signals: `trending`, `like`, `danger`, `success` follow the same
re-derivation. Topic colours are separate names (`catDate`, `catFriends`, …)
so a topic never borrows the app accent.

### Rules

- Text never sits on a translucent fill without checking contrast. Put text
  on `surface` or `glassScrim`.
- Tint grounds and type toward the mode's hue. White is used for text on the
  strong action fill.
- One accent posture per screen. Photos are the other colour; keep chrome
  neutral.
- Both appearances share shadow geometry, glass layers and surface shapes.
  Shadow opacity and glass colors come from the active palette.

## Type

Inter, one family. Six roles, read through `AppTypography`
(`lib/theme/app_typography.dart`):

| Role | Size / line | Weight | Tracking | Use |
| --- | --- | --- | --- | --- |
| `display` | 40 / 1.05 | 700 | −1.2 | hero numbers, one-line announcements |
| `headline` | 28 / 1.15 | 700 | −0.8 | screen titles, hero headings |
| `title` | 17 / 1.3 | 600 | — | section titles, card headings |
| `body` | 15 / 1.5 | 400 | — | primary prose |
| `caption` | 12.5 / 1.4 | 400 | — | metadata, subtitles |
| `label` | 13 / 1.3 | 600 | — | buttons, chips, control labels |

Weights are 400, 600 and 700 only. Screens and widgets never hand-write
`fontSize`, raw `BorderRadius.circular(<number>)` or `w500`/`w800`/`w900`;
`test/design_system_test.dart` fails the build if they appear outside
`lib/theme/`.

- No letter-spaced capitals, no eyebrow lines, no italic word inside a title.
- Numbers in stats use weight and size, not colour.

## Layout

4 pt ladder (`AppSpace`). Page padding is 20 px. Three radii (`AppRadius`):
`card` 20, `control` 14, `pill` full. Cards use `card`; buttons, fields,
segments and small thumbnails (for example the 64 px Profile saves strip) use
`control`; chips and capsule controls use `pill`.

The Home hero is a photograph at 42% of the viewport height (320–420 px), with
the display headline in a 300 px box on a black scrim only, and the search pill
and best-spot card at its bottom edge. The light card follows right below.

The bottom bar is a 68 px floating capsule with 14 px side margins and 8 px
lift; scrollable tabs add 12 px clearance. Four destinations frame a circular
filled add action in the middle of the bar. The selected destination carries
one signal (accent icon and label); selected chips and sort pills fill with the
ink `action` token, never accent. Both appearances share this layout. Map
overlays use flat material for performance.

## Map

The map is the same in both appearances: one canvas family, one label layer,
the same pins, controls and card. Dark uses Esri Canvas Dark Gray; light uses
Esri Canvas Light Gray, which shares its geometry and labels. Match appearance
picks one by day and the other at night. Street (OpenStreetMap) stays as the
fallback when a canvas cannot load. Never pair a colored street map with the
app chrome in light mode, because the map then looks like another app.

## Components (`lib/widgets/ui_kit.dart`)

- `AppCard` — the only card surface.
- `AppPill` — filled, glass or quiet action, 48 px tall.
- `AppRoundButton` — 44 px glass control; filled variant for the one primary.
- `ScreenTitle` — title, optional subtitle, back and trailing controls.
- `SectionTitle` — sentence-case heading with a text action.
- `MenuRow` / `MenuCard` — settings and profile menus.
- `StatColumn` — one number over its label.
- `SpotRow` (`widgets/spot_row.dart`) — the shared spot row.

Screens must use these instead of re-inventing a card, pill or row.

## Motion

One system: `AppMotion` (`lib/theme/app_animations.dart`). App routes push with
`AppMotion.slideUp` / `slideUpModal` (short fade and slide); Material routes
keep their platform defaults. The theme no longer installs an instant
page-transition builder. Navigation selection changes in place, presses scale
briefly, and upload steps use short fades and slides. Every duration goes
through `AppMotion.durationOf` so `MediaQuery.disableAnimations` reduces it to
zero. Keep lists free of staggered reveals and let map pan, 360 look and sheet
drag follow the user directly.

## Accessibility

- Tap targets at least 44 pt (`AppLayout.minTapTarget`). Sort chips and
  glass pills use the full 48 pt height.
- Text buttons use the accent colour in both modes. `colorScheme.primary` is
  the strong dark action fill, so a default button that borrows it reads dim
  on the dark ground.
- Every icon-only control has a semantics label; selected tabs expose
  `selected: true`.
- Body and caption text clear WCAG AA in both modes; `test/design_system_test.dart`
  asserts the main pairs.
- Do not encode meaning in colour alone: selected sort chips also carry text.

## Verification

`flutter analyze` and `flutter test` are the floor. The palette, contrast,
bar geometry, type roles, raw-value ban and 360 detection have dedicated tests.
Render screenshots in both modes before calling a visual change done, and look
at them. `test/main_screens_golden_test.dart` covers Home, Saved, Profile,
Settings, Spot Detail, Search, Submit and Map in both appearances (16 goldens
in `test/goldens/`). Run it with
`TZ=UTC PHOTOSPOT_GOLDENS=1 flutter test test/main_screens_golden_test.dart --dart-define=APP_VERSION=1.0.0`
(add `--update-goldens` to refresh). Generate them on Linux with `TZ=UTC`: text
rendering differs by OS, and solar times use the local zone, so CI compares
them on `ubuntu-latest` in UTC. The light countdown and sun dial read an
injectable `clock` so their goldens do not drift by the minute. Map tiles need
network, so the map golden captures the canvas, pin and chrome; the tile
failure notice is expected in tests.
