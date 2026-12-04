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
2. **A glass material exists, but the bar does not use it.**
   `lib/widgets/glass.dart` already provides `GlassPanel` (backdrop blur +
   white tint gradient + hairline rim + shadow) and `GlassIconButton`, and
   `auth_screen`, `spot_detail_screen` and `map_screen` all build on them.
   `_NavBar` does not — it is a plain opaque `DecoratedBox`. Worse, the
   material cannot serve the bar as it stands: it has no **tone** concept, so
   there is no way to guarantee contrast for text sitting on glass over bright
   photography, and it has no **flat** form, so sheets, dialogs and snackbars
   cannot adopt it without paying for a `BackdropFilter` behind an already
   dimmed barrier, where the blur does nothing visible.
3. **Two glass tokens are declared and never used.** `AppColors.glassScrim`
   (the scrim that would provide that contrast guarantee) and
   `AppColors.glassHighlight` (the specular top edge that makes glass read as
   glass) appear only in `app_theme.dart`. `GlassPanel` also has no specular
   edge, which is why its surfaces read as tinted panels rather than as lit
   material.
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

Extend the existing `lib/widgets/glass.dart`. `GlassPanel` stays the app's one
frosted material; it gains two enums rather than a second widget competing with
it:

```dart
enum GlassTone { subtle, strong }
enum GlassForm { blur, flat }

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 26,
    this.padding,
    this.margin,
    this.tint,
    this.borderColor,
    this.shadows,
    this.tone = GlassTone.subtle,   // new
    this.form = GlassForm.blur,     // new
  });
}
```

Both new parameters default to today's behaviour, so the six existing call
sites (four `GlassPanel`, two `GlassIconButton` — two in `auth_screen`, one in
`spot_detail_screen`, three in `map_screen`) are visually unchanged apart from
gaining the specular edge (below).

`GlassIconButton` gains only the two optional parameters `loading` and
`shadows` (§4.4); its blur stays a hard-coded 18, which suits a 44–48dp
control.

Two forms, because blurring behind a modal barrier is wasted work:

- **`GlassForm.blur`** — for chrome that sits over *live content*: the current
  `ClipRRect → BackdropFilter → Container` chain, unchanged. Used by the
  navbar, app bars, sticky bars and map chips.
- **`GlassForm.flat`** — for surfaces over an already-dimmed barrier (bottom
  sheets, dialogs, snackbars): the same fill, border, specular edge and
  shadow, with the `BackdropFilter` omitted. It looks identical to the eye and
  costs nothing; a blur behind a flat barrier cannot change any pixel.

Material recipe:

| part | token |
|---|---|
| fill, `subtle` | unchanged: the existing gradient from `glassFillStrong` (`0x24FFFFFF`) to `0x08FFFFFF` |
| fill, `strong` | **flat** `AppColors.glassScrim`, value changed from `0xB308090B` to `0xD908090B` — no white gradient (see below) |
| border | `glassBorder` (`0x26FFFFFF`), 1px — already the default |
| specular edge | new: 1px vertical gradient from `glassHighlight` (`0x59FFFFFF`) to transparent over the top ~48px, painted above the fill and below the child |
| shadow | existing default (`0x73000000`, 26 blur) unless `shadows` is passed |
| blur | existing default 26; the navbar passes 24 |

**Tone rule:** any surface that carries text *without its own opaque fill*
uses `GlassTone.strong`; surfaces whose text sits on a child fill (a map
chip's pill, a text field's `fillColor`) keep `subtle`. The navbar, submit app
bar and spot-detail action bar are `strong`; map chips, the search field and
small controls stay `subtle`.

**Why strong tone drops the white gradient.** The naive approach — keep
`GlassPanel`'s white gradient and put a scrim under it — fails. `glassScrim`
at `0xB3` (70%) over bright content gives `#525354`; laying the gradient's
`glassFillStrong` (`0x24`, 14% white) over that lands at ≈`#6A6A6A`, against
which `textSecondary #9298A3` manages only **1.9:1**. So strong tone uses a
flat scrim with no gradient on top. At `0xD908090B` (85% of the page ground)
the same worst case (pure white content passing underneath) gives:

| text | token | worst-case contrast |
|---|---|---|
| primary | `textPrimary #F5F5F7` | ≈12.6:1 |
| secondary | `textSecondary #9298A3` | ≈4.8:1 |

Both clear WCAG AA. The bar still reads as glass — 15% of the blurred content
shows through, and the border plus specular edge carry the material — while
text on it cannot fail. A widget test computes this composite and asserts
≥4.5:1 for both tokens, so the value cannot drift.

`GlassPanel` must not alter semantics (no `ExcludeSemantics`), must render its
child identically when `disableAnimations` is on (blur is not motion), and
must keep clipping its child to the radius.

### 4.2 The floating navbar

All in `lib/screens/root_shell.dart`, narrow layout only. The wide
`NavigationRail` keeps its structure and adopts the new indicator and Add
treatment, but uses the **flat** glass form: it sits *beside* the content
rather than over it, so a `BackdropFilter` there would only blur the scaffold
background.

**Geometry** (constants in `AppLayout`):

| constant | value | note |
|---|---|---|
| `navBarHeight` | `60 → 76` | capsule height |
| `navBarLift` | `10` (new) | air between the capsule and the physical bottom — the bar's own bottom padding |
| `navBarSideMargin` | `16` (new) | air on the left and right |
| `navBarClearance` | `16` (new) | air above the capsule, added by the shell |
| `addButtonSize` | `56` (unchanged) | diameter of the Add disc |

```dart
/// Distance from the physical bottom to the top of the floating capsule:
/// lift + capsule + the system gesture inset the bar sits above.
static double floatingBarExtentOf(BuildContext context) =>
    navBarLift + navBarHeight + MediaQuery.of(context).padding.bottom;
```

The bar widget is `SafeArea(top: false) → Padding(h: 16, b: 10) →
GlassPanel(tone: strong, form: blur, borderRadius: 38, blur: 24) → Row of
five slots`, so it reports a height of `10 + 76 + gesture inset` and touches no
edge: 16px of air on both sides and 10px below.

**How the body learns where the bar is.** With `extendBody: true`, Flutter's
`_BodyBuilder` sets the body's `MediaQuery.padding.bottom` to
`max(systemInset, bottomNavigationBar height)` — the padding is *replaced*, not
zeroed (verified against `material/scaffold.dart`). The body is therefore told
exactly where the bar is; the shell must not add that distance again.

**Layout change:**

- The narrow `Scaffold` gains `extendBody: true`, so content passes behind the
  whole bar region — including the side margins, which is what makes the blur
  do visible work.
- The shell wraps each **scrollable** tab (`Home`, `Saved`, `Profile`) in
  `Padding(bottom: navBarClearance)`. Each of those tabs is or gains
  `SafeArea(top: false)`, which absorbs the framework's bar-height padding; the
  shell's 16px then sits on top, so the last row stops 16px above the capsule.
  `HomeScreen` is the only tab without a `SafeArea` today and gains one —
  without it its `ListView` would receive no padding at all and would run
  straight under the capsule.
- `MapScreen` stays full-bleed and is the one tab the shell does **not** pad.
  Its floating place card is `Positioned`, which ignores `MediaQuery`, so it
  sets `bottom: AppLayout.floatingBarExtentOf(context) + navBarClearance`
  explicitly.
- `pageBottomPad` (32) is unchanged for every non-shell screen.

The invariant, asserted by a test: for any scrollable tab, the gap between the
last item's bottom edge and the capsule's top edge is ≥ `navBarClearance`, and
never negative.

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
| Map circular controls (`_MapControl`, 3 call sites) | `screens/map_screen.dart` | migrate onto `GlassIconButton`, gaining an optional `loading` flag and an optional `shadows` so the map's drop shadow survives — today it hand-rolls `ClipOval → BackdropFilter(22)` and is the last blur in the app defined outside `glass.dart`. Its fill moves from `0x29FFFFFF` to `GlassIconButton`'s `0x3D0A0A0B`: a deliberate darkening that lifts icon contrast over bright map tiles |
| Bottom sheets (update prompt, location prompt, edit profile, edit spot, preferences) | `widgets/update_sheet.dart`, `widgets/location_prompt.dart`, `widgets/edit_profile_sheet.dart`, `widgets/edit_spot_sheet.dart`, theme `bottomSheetTheme` | flat / strong |
| Dialogs (confirmations, moderation) | theme `dialogTheme` | flat / strong |
| Snackbars | theme `snackBarTheme` | flat / strong |

Theme-level changes belong in `AppTheme.dark` so every sheet and dialog gets
the material without touching its call site: `backgroundColor: Colors.transparent`
on `bottomSheetTheme`/`dialogTheme`, with the visible surface supplied by
`GlassPanel(form: flat, tone: strong)` in the sheet's own builder. Material
will not wrap itself in a surface, so each sheet body gains one wrapper — five
builders, listed above.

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
- `AppLayout`: `navBarHeight` changes value, three constants are added
  (`navBarLift`, `navBarSideMargin`, `navBarClearance`) and one context-aware
  helper (`floatingBarExtentOf`).
- `GlassPanel`: two new enums plus two defaulted parameters. `GlassIconButton`:
  two new optional parameters (`loading`, `shadows`).
- `AppInfo`: one new getter (`sitePage`) plus one optional build-time define,
  `SITE_URL` (default: derived from `GITHUB_REPO`).
- `AppColors.glassScrim`: value changes from `0xB308090B` to `0xD908090B`
  (§4.1); it is currently declared and never read, so nothing else moves.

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
  scrollable tab stops ≥ `navBarClearance` above the capsule's top edge —
  measured from real laid-out rectangles, so both double-padding (a large gap)
  and under-padding (content tucked under the glass) fail.
- `test/settings_screen_test.dart` — assert the *Website* row exists and opens
  the derived URL.
- `test/design_system_test.dart` — strong-tone glass clears 4.5:1 against a
  white backdrop; `navBarHeight`, `navBarLift`, `navBarSideMargin` and
  `navBarClearance` hold their specified values, so a drift in any of them
  fails loudly rather than silently opening a gap or closing one.
- `test/responsive_smoke_test.dart`, `test/flows_smoke_test.dart` — update any
  assertion that assumed a FAB.

**New**

- `test/glass_panel_test.dart` — `GlassForm.flat` builds no `BackdropFilter`
  while `blur` does; `GlassTone.strong` renders a flat `glassScrim` fill and
  no white gradient while `subtle` keeps the existing gradient; the specular
  edge is painted; child semantics survive; reduced-motion keeps the control
  interactive.
- `test/glass_panel_test.dart` also asserts, by reading `lib/`, that no file
  other than `lib/widgets/glass.dart` contains `BackdropFilter`. This is the
  regression guard for acceptance criterion 4 — a future screen that hand-rolls
  a blur fails the suite instead of quietly forking the material.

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
4. `GlassPanel` is the only glass primitive: it supplies the material for the
   bar, the app's chrome, sheets and dialogs, and no surface outside
   `lib/widgets/glass.dart` opens a `BackdropFilter` — `_MapControl` in
   `map_screen` is migrated to `GlassIconButton` to get there. The existing
   call sites in `auth_screen`, `spot_detail_screen` and `map_screen` keep
   compiling and keep their current appearance apart from the specular edge.
5. Every new animation is spring/settle based and disappears under
   reduced-motion without removing any control.
6. Settings links to `https://0x-shadow.github.io/PhotoSpots/` (or the fork's
   own site), with a clipboard fallback.
7. `flutter analyze` clean, all tests green, web release builds.
