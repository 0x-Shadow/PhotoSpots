# PhotoSpot design system

Two modes, one system. Light is warm paper; dark is ink blue. Dark mode is
a second rendering, not an inversion: ground, type, surface and signal are each
re-derived for the dark field.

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
| `background` | `#F5F3EE` | `#0B0F17` | page ground |
| `surface` | `#FFFFFF` | `#151B26` | cards |
| `surfaceElevated` | `#FFFFFF` | `#1B2331` | sheets, dialogs |
| `hairline` | 8% ink | 12% white | dividers, card rims |
| `textPrimary` | `#1B1813` | `#F2F5FA` | headings, values |
| `textSecondary` | `#625C52` | `#A9B2C1` | body, labels |
| `textFaint` | `#6F695F` | `#8E98A8` | captions (AA on ground) |
| `action` | `#1B1813` | `#202836` | strong pill fill |
| `onAction` | `#FFFDF9` | `#F2F5FA` | text on the pill |
| `accent` | `#C2410C` | `#4C8DFF` | one signal per screen |
| `accentSoft` | 12% accent | 15% accent | selected backgrounds |
| `glassScrim` | `#F7FBFAF7` | `#F210151F` | bar and sheet material |
| `glassBorder` | 10% ink | 14% white | glass rim |
| `glassControl` | `#D9FFFFFF` | `#D91A2130` | round controls |
| `star` | `#E0A100` | `#F5C451` | ratings only |

Signals: `trending`, `like`, `danger`, `success` follow the same
re-derivation. Topic colours are separate names (`catDate`, `catFriends`, …)
so a topic never borrows the app accent.

### Rules

- Text never sits on a translucent fill without checking contrast. Put text
  on `surface` or `glassScrim`.
- No pure `#000` or `#FFF` for ground or type. Tint toward the mode's hue.
- One accent posture per screen. Photos are the other colour; keep chrome
  neutral.
- Dark mode removes drop shadows (`AppShadows.card` is empty). Elevation is
  the lightness step from `background` to `surface`.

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
destinations frame a filled round add action in the middle of the bar. Night
surfaces are solid, with no blur and no specular edge.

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

Navigation, list reveals and press feedback are instant. The only motion left
is direct manipulation: map pan/zoom, 360 look/zoom, sheet drag. Honour
`MediaQuery.disableAnimations` for anything that remains.

## Accessibility

- Tap targets at least 44 pt (`AppLayout.minTapTarget`).
- Every icon-only control has a semantics label; selected tabs expose
  `selected: true`.
- Body and caption text clear WCAG AA in both modes; `test/design_system_test.dart`
  asserts the main pairs.
- Do not encode meaning in colour alone: selected sort chips also carry text.

## Verification

`flutter analyze` and `flutter test` are the floor. The palette, contrast,
bar geometry and 360 detection have dedicated tests. Render screenshots in
both modes before calling a visual change done, and look at them.
