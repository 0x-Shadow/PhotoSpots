# PhotoSpot — floating glass chrome pass

Date: 2026-12-04
Status: awaiting spec review
Scope: rebuild the bottom bar as a floating glass capsule, apply one glass
material to the app's chrome, and link the GitHub Pages site from inside the
app.

## 1. Problem

1. **The bottom bar reads as a strip, not as a surface.** `_NavBar` in
   `lib/screens/root_shell.dart` is a 60px opaque strip with a hairline top
   border, and its own comment defends that choice ("a bar that is part of the
   chrome never makes the user wonder how much content is hiding behind it").
   It touches two edges, it is flush with the viewport, and it has no depth.
   The product ask is the opposite: big, lifted clear of every edge, and
   obviously floating.
2. **The glass tokens exist and are unused.** `AppColors.glassFill`,
   `glassFillStrong`, `glassBorder`, `glassHighlight` and `glassScrim` are
   declared in `lib/theme/app_theme.dart` and referenced nowhere. An earlier
   approved spec (2026-11-26, §4.4) called for a backdrop-blurred bar with an
   animated indicator; it was never built. There is no shared glass primitive,
   so any future frosted surface would be hand-rolled.
3. **`BackdropFilter` is effectively unused across the app**, so nothing
   currently reads as Apple-style material: sheets, dialogs, app bars and map
   chips are all flat fills with hairline borders.
4. **The site is not reachable from the app.** Settings offers a
   *Repository* row (`AppInfo.releasesPage`) but no link to the deployed
   landing page at `https://0x-shadow.github.io/PhotoSpots/`.
5. **The Add action floats as a FAB over the content it is meant to act on.**
   The shell already carries a workaround — `MapScreen.spotCardOpen` makes the
   FAB hide whenever the map's place card opens, because they fight for the
   same corner.

## 2. Goals / non-goals

**Goals**

- A bottom bar that is visibly *in the air*: taller, rounded, detached from
  every edge, frosted, shadowed.
- One glass material, defined once, used by the bar and by the app's chrome.
- The Add action becomes part of the bar, so it is always in the same place
  and never overlaps a map card.
- Motion that reads as Apple: a spring selection indicator, a settle on tab
  change, an entrance for the bar — all honouring reduced-motion.
- A *Website* row in Settings that opens the deployed landing page.

**Non-goals (explicitly out of scope)**

- No light mode. The app's identity is the dark "night atlas"; a second theme
  doubles the contrast work and glass reads strongest on dark.
- No hide-on-scroll bar. It is janky over a map and contradicts "Add is always
  findable".
- No reordering inside any screen. Content order, sections and typography stay
  as they are; the only layout changes are the shell's bar geometry and the
  bottom inset the shell owns (§4.2), because that is what makes the bar float.
- No new dependencies. `flutter_map`, `provider`, `url_launcher` and friends
  are unchanged; glass is `dart:ui`'s `ImageFilter.blur`.
- No rework of the publish/GPS flow — that landed in 1.0.36
  (`509638d`).

## 3. Constraints

- Text contrast stays at WCAG AA (4.5:1) **worst case**, including glass over
  bright photography. The spec must state how that is guaranteed, not assume it.
- ≥44dp tap targets on every destination; the bar is a primary control.
- `flutter analyze` clean, `flutter test` green, `flutter build web --release`
  succeeds.
- Reduced-motion (`MediaQuery.disableAnimations`) must remove every new
  animation while keeping every new control usable.
- Backdrop blur is expensive; the number of live `BackdropFilter`s on screen at
  once must stay bounded and deliberate.

## 4. Design

### 4.1 The glass primitive

New file `lib/widgets/glass.dart`:

```dart
enum GlassTone { subtle, strong }

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.tone = GlassTone.subtle,
    this.form = GlassForm.blur,
    this.radius = const BorderRadius.all(Radius.circular(AppRadius.lg)),
    this.blur = 24,
    this.padding,
    this.shadow = true,
  });
}
```

Two forms, because blurring behind a modal barrier is wasted work:

- **`GlassForm.blur`** — for chrome that sits over *live content*: `ClipRRect` →
  `BackdropFilter(ImageFilter.blur(sigmaX, sigmaY, tileMode: decal))` →
  fill → hairline border → specular top edge → shadow → child. Used by the
  navbar, app bars, sticky bars and map chips.
- **`GlassForm.flat`** — for surfaces over an already-dimmed barrier (bottom
  sheets, dialogs): the same border, specular edge and shadow, **no**
  `BackdropFilter`. It looks identical to the eye and costs nothing.

Material recipe (all five tokens already in `AppColors`):

| part | token |
|---|---|
| fill | `form == blur ? glassFill (0x14FFFFFF) : glassFillStrong (0x24FFFFFF)`, plus `tone == strong ? glassScrim (0xB308090B) : transparent` |
| border | `glassBorder` (`0x26FFFFFF`), 1px |
| specular edge | 1px vertical gradient from `glassHighlight` (`0x59FFFFFF`) to transparent over the top ~48px |
| shadow | `AppShadows.floating` |
| blur | 24 (navbar, app bars), 16 (chips, small controls) |

**Tone rule:** any surface that carries text *without its own opaque fill*
uses `GlassTone.strong`; surfaces whose text sits on a child fill (a map chip's
pill, a text field's `fillColor`) use `subtle`. The navbar, submit app bar and
spot-detail action bar are `strong`; map chips, the search field and small
controls are `subtle`.

**Contrast guarantee.** Strong tone layers `glassScrim` (`0xB308090B`, 70% of
the page ground) under the fill. Worst case is bright white content passing
underneath: the composite ground lands near `#3E3E3E`, against
`textPrimary #F5F5F7` that is ≈12:1 and against `textSecondary #9298A3`
≈4.6:1 — both pass. A widget test asserts the strong-tone composite clears
4.5:1 against a white backdrop, so this cannot silently regress. `subtle` is
never used where text depends on the glass itself for contrast.

`GlassSurface` must not alter semantics (no `ExcludeSemantics`), must render
its child identically when `disableAnimations` is on (blur is not motion), and
must clip its child so rounded corners hold.

### 4.2 The floating navbar

All in `lib/screens/root_shell.dart`, narrow layout only. The wide
`NavigationRail` keeps its structure and adopts the new indicator and Add
treatment, but uses the **flat** glass form: it sits *beside* the content
rather than over it, so a `BackdropFilter` there would only blur the scaffold
background.

**Geometry** (new/changed constants in `AppLayout`):

| constant | value | note |
|---|---|---|
| `navBarHeight` | `60 → 76` | capsule height |
| `navBarLift` | `10` (new) | air between the capsule and the bottom edge |
| `navBarSideMargin` | `16` (new) | air on the left and right |
| `navBarClearance` | `16` (new) | air above the capsule, supplied by the content inset rather than by the bar widget |
| `floatingBarClearance` | `76 + 10 + 16 = 102` (new) | `navBarHeight + navBarLift + navBarClearance` — the content inset |
| `addButtonSize` | `56` (unchanged) | diameter of the Add disc |

The bar widget is `SafeArea(top: false) → Padding(h: 16, b: 10) →
GlassSurface(strong, radius: pill) → Row of five slots`, so it reports a height
of `10 + 76 + gesture inset` and therefore touches no edge: 16px of air on
both sides and 10px below. The 16px of air *above* it comes from
`floatingBarClearance` applied to scrollable content, which is 102 against the
bar's own 86 — the difference is exactly `navBarClearance`.

**Layout change:** the narrow `Scaffold` gains `extendBody: true`, so content
passes behind the *whole* bar region — including the side margins, which is
what makes the blur do visible work. The shell wraps each scrollable tab
(`Home`, `Saved`, `Profile`) in `Padding(bottom: AppLayout.floatingBarClearance)`
so the last row always clears the capsule. `HomeScreen` additionally gains
`SafeArea(top: false)` — it is the only tab without one today, and with
`extendBody` its list now reaches the physical bottom; `Saved` and `Profile`
already declare a `SafeArea`, whose inner padding is then simply consumed
already. `MapScreen` stays full-bleed and insets its own floating place card by
the same clearance. `pageBottomPad` (32) is unchanged for every non-shell
screen.

This also deletes `floatingActionButton`, `floatingActionButtonLocation` and
the `MapScreen.spotCardOpen` listener from the shell — the FAB hack exists
only because the FAB overlapped the map card. `MapScreen.spotCardOpen` itself
stays: the map screen still sets it.

**Five slots:** `Home · Map · [Add] · Saved · Profile`.

- Destinations: icon 24px over an 11.5px label, both always visible (never
  icons-only — four destinations need names). Inactive `textSecondary`,
  active `accent` icon with `textPrimary` label at w700.
- Indicator: a sliding pill (64×34, `accentSoft` fill, 1px `glassHighlight`
  inner border) positioned behind the icon, animated with a spring (§4.3).
- Slots are `Expanded`, so the weight change between states cannot move the
  row — only the label's own width changes inside a fixed box, and the bar
  never twitches.
- **Add**: a 56px white disc (`AppColors.action`) in the centre slot, built
  *outside* the glass `ClipRRect` so it can break the capsule's top edge by
  ~14px — the one element allowed to escape the material. Keeps the semantic
  label `Add a spot`, opens `SubmitScreen` exactly as today.

**Semantics** are unchanged in shape: each destination is
`Semantics(button, selected, label)`; Add stays `Semantics(button, 'Add a
spot')`. The existing `nav_bar_test.dart` assertions for those keep passing.

### 4.3 Motion

Added to `AppMotion` / the shell, all behind `disableAnimations`:

- **Selection:** `AnimationController` + `SpringSimulation` (mass 1,
  stiffness ≈300, damping ≈0.85) driving the indicator's horizontal position —
  a settle, not a linear slide. Duration resolves from the simulation's
  settling time, capped at 420ms.
- **Tab change:** keep the existing fade + 0.985→1.0 scale, and add a 1.012 →
  1.0 "settle" on the incoming screen so the switch feels weighted.
- **Bar entrance:** one-shot 24px rise + fade over `AppMotion.layout`, played
  once when the shell first builds.
- **Add press:** reuse `PressButton` (scale + `HapticFeedback.selectionClick`),
  so the new control behaves like every other control in the app.

### 4.4 Applying glass to key surfaces

Surfaces only — no screen's content order changes.

| surface | file | form / tone |
|---|---|---|
| Submit modal app bar, back button, step chip | `screens/submit_screen.dart` | blur / strong (the title sits on it) |
| Spot detail sticky action bar | `screens/spot_detail_screen.dart` | blur / strong (its labels sit on it) |
| Map chrome: *My location* pill, filter/sort chips, search field | `screens/map_screen.dart` | blur / subtle (each carries its own opaque pill fill) |
| Search screen field | `screens/search_screen.dart` | blur / subtle |
| Bottom sheets (update prompt, location prompt, edit profile, edit spot, preferences) | `widgets/update_sheet.dart`, `widgets/location_prompt.dart`, `widgets/edit_profile_sheet.dart`, `widgets/edit_spot_sheet.dart`, theme `bottomSheetTheme` | flat / strong |
| Dialogs (confirmations, moderation) | theme `dialogTheme` | flat / strong |
| Snackbars | theme `snackBarTheme` | flat / strong |

Theme-level changes belong in `AppTheme.dark` so every sheet and dialog gets
the material without touching its call site: `backgroundColor:
Colors.transparent` on `bottomSheetTheme`/`dialogTheme`, with the visible
surface supplied by `GlassSurface` in the sheet's own builder (Material will
not wrap itself, so each sheet body gains one wrapper — five builders, listed
above).

Where a sheet already sits over a scrim, the flat form is used deliberately and
the reason is recorded in the widget's doc comment, so a later reader does not
"fix" it by adding a blur that does nothing.

### 4.5 Website link

`lib/app_info.dart` gains:

```dart
static const siteUrlOverride =
    String.fromEnvironment('SITE_URL', defaultValue: '');

/// The deployed landing page, derived from the repository the same way
/// [releasesPage] is: a GitHub project page lives at <owner>.github.io/<repo>.
static Uri get sitePage {
  if (siteUrlOverride.isNotEmpty) return Uri.parse(siteUrlOverride);
  final segments = githubRepo.split('/');
  return Uri.parse('https://${segments.first.toLowerCase()}.'
      'github.io/${segments.last}/');
}
```

For `0x-Shadow/PhotoSpots` this resolves to
`https://0x-shadow.github.io/PhotoSpots/`, and a fork with `GITHUB_REPO`
overridden points at its own site instead of ours — the same rule the release
links already follow.

Settings (`screens/settings_screen.dart`, *Support & About* section) gains an
`_ActionRow` between *Contact support* and *Repository*:

- icon `Icons.language_rounded`, label `Website`, subtitle `Lisbon photo spots
  · field guide`
- opens with `launchUrl(uri, mode: LaunchMode.externalApplication)`; on failure
  copies the URL to the clipboard and confirms with a SnackBar — mirroring
  `_openRepository` exactly, extracted into one shared `_openExternal` helper
  so the two rows cannot drift.

## 5. Data and dependencies

- No new packages, no new preferences, no new network calls.
- One new constant set in `AppLayout`, one new widget file, one new getter in
  `AppInfo`.
- Optional build-time define: `SITE_URL` (default: derived from `GITHUB_REPO`).

## 6. Error handling

| Failure | Behaviour |
|---|---|
| Website link cannot be opened | URL copied to clipboard + confirming SnackBar (same as the repository row) |
| Reduced motion enabled | all new animation durations become zero; indicator appears in place; nothing becomes unreachable |
| Very small viewport (<360dp wide) | the capsule's inner width is the viewport minus 32px; five `Expanded` slots share it and labels ellipsize rather than wrap, so nothing overflows |
| Bright content under the bar | strong tone guarantees AA (§4.1), enforced by a test |
| Publish failures | unchanged — 1.0.36 already surfaces the backend reason |

## 7. Testing and verification

**Updated**

- `test/nav_bar_test.dart` — delete "the add button steps aside while a spot
  card is open" (the behaviour is intentionally gone); keep the remaining four
  assertions (Add present on every tab, Add opens submit, selected semantics,
  wide rail exposes Add); add: the bar contains a `BackdropFilter`, Add is
  inside the bar rather than a `FloatingActionButton`, and the last item of a
  scrollable tab clears the capsule (`extendBody` regression guard).
- `test/settings_screen_test.dart` — assert the *Website* row exists and opens
  the derived URL.
- `test/design_system_test.dart` — strong-tone glass clears 4.5:1 against a
  white backdrop; `floatingBarClearance` equals
  `navBarHeight + navBarLift + navBarClearance`.
- `test/responsive_smoke_test.dart`, `test/flows_smoke_test.dart` — update any
  assertion that assumed a FAB.

**New**

- `test/glass_surface_test.dart` — flat tone builds no `BackdropFilter`; blur
  tone clips its child to the radius; child semantics survive; reduced-motion
  keeps the control interactive.

**Gate:** `flutter analyze` → `flutter test` → `flutter build web --release`
→ `flutter build apk --debug`.

**Manual pass:** bar floats with content visibly scrolling beneath it; the
indicator springs between all four destinations; Add is reachable one-handed on
every tab and no longer collides with the map card; sheets and dialogs show the
new material; *Website* opens the landing page; reduced-motion (developer
option *Remove animations*) leaves everything usable.

## 8. Acceptance criteria

1. The bottom bar is 76px tall, rounded, and separated from the left, right
   and bottom edges — no edge contact at any viewport width.
2. Content scrolls visibly underneath a frosted bar; the bar's text stays at
   AA contrast over bright content.
3. Add lives inside the bar, is labelled `Add a spot`, works from every tab,
   and the FAB plus its `spotCardOpen` workaround are gone from the shell.
4. One `GlassSurface` primitive supplies the material for the bar, the app's
   chrome, sheets and dialogs; no surface hand-rolls a blur.
5. Every new animation is spring/settle based and disappears under
   reduced-motion without removing any control.
6. Settings links to `https://0x-shadow.github.io/PhotoSpots/` (or the fork's
   own site), with a clipboard fallback.
7. `flutter analyze` clean, all tests green, web release builds.
