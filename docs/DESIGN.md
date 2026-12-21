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

Inter, one family. Sizes: display 42/44, screen title 30, section 17,
body 14–15.5, caption 12–12.5. Weights: 700 for titles, 500–600 for
controls, 400 for body.

- No letter-spaced capitals, no eyebrow lines, no italic word inside a title.
- Numbers in stats use weight and size, not colour.

## Layout

4 pt ladder (`AppSpace`). Page padding is 20 px. Cards use radius 24, rows 20,
thumbnails 14, pills full. The bottom bar is a 68 px floating capsule with
14 px side margins and 8 px lift; scrollable tabs add 12 px clearance. Four
destinations frame a filled add action in the middle of the bar. Both
appearances share this layout. Map overlays use flat material for performance.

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

Routes fade and move slightly, navigation selection changes in place, and
presses scale briefly. Upload steps and map previews use short fades and slides.
Respect `MediaQuery.disableAnimations`. Keep lists free of staggered reveals
and let map pan, 360 look and sheet drag follow the user directly.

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
bar geometry and 360 detection have dedicated tests. Render screenshots in
both modes before calling a visual change done, and look at them.
