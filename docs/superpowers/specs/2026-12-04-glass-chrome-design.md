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

Two forms, because a blur is only worth its cost when live content scrolls
behind it:

- **`GlassForm.blur`** — for chrome that sits over *live content*: the current
  `ClipRRect → BackdropFilter → Container` chain, unchanged. Used by the
  navbar, app bars, sticky bars and map chips.
- **`GlassForm.flat`** — for a surface that sits over a *static* background,
  where a blur would only sample one colour: the wide `NavigationRail`, which
  sits beside the content over flat `AppColors.background`. Same fill, border,
  specular edge and shadow, `BackdropFilter` omitted. Sheets and dialogs do
  **not** use it — they are themed instead (§4.4).

Material recipe:

| part | token |
|---|---|
| fill, `subtle` | unchanged: the existing gradient from `glassFillStrong` (`0x24FFFFFF`) to `0x08FFFFFF` |
| fill, `strong` | **flat** `AppColors.glassScrim`, value changed from `0xB308090B` to `0xD908090B` — no white gradient (see below) |
| border | `glassBorder` (`0x26FFFFFF`), 1px — already the default |
| specular edge | new: `glassHighlight` (`0x59FFFFFF`) at the very top rim, fading to transparent by **y = 10px**, painted above the fill and below the child |
| shadow | existing default (`AppShadows.floating`: `0x73000000`, 26 blur, −6 spread, offset (0,12)) unless `shadows` is passed |
| blur | existing default 26; the navbar passes 24 |

**Tone rule:** any surface that carries text *without its own opaque fill*
uses `GlassTone.strong`; surfaces whose text sits on a child fill (a map
chip's pill, a text field's `fillColor`) keep `subtle`. The navbar and the
spot-detail sticky bar are `strong`; the home hero pill, the wide rail and
small controls stay `subtle`.

**Why strong tone drops the white gradient.** The naive approach — keep
`GlassPanel`'s white gradient and put a scrim under it — fails. `glassScrim`
at `0xB3` (70%) over bright content gives `#525254`; laying the gradient's
`glassFillStrong` (white at 14%) over that lands at `#6A6A6C`, against which
`textSecondary #9298A3` manages only **1.86:1**. So strong tone uses a flat
scrim with no gradient on top. At `0xD908090B` the same worst case (pure white
content passing underneath) gives `#2D2E2F`:

| text | token | worst-case contrast |
|---|---|---|
| primary | `textPrimary #F5F5F7` | **12.50:1** |
| secondary | `textSecondary #9298A3` | **4.69:1** |

Both clear WCAG AA, and 15% of the blurred content still shows through, so it
reads as glass.

**The specular edge is the trap, so the spec pins it.** `textSecondary` sits at
relative luminance 0.312; against pure white it needs the ground at luminance
≤ 0.030, i.e. **no brighter than `#2D2D2D`**. Our composite is `#2D2E2F` — the
margin is 0.19 of a ratio point, and *any* added white on top of it destroys
the pass: a specular reaching y = 16px would drop the ground to ≈`#646464` and
the label to **2.04:1**. Therefore:

- The specular fades out by **y = 10px**, and
- every `strong`-tone surface must keep **≥16px of clearance above its first
  line of text or icon**. The navbar clears this naturally (its icon column
  starts at y ≈ 16 in a 76px capsule); an app bar clears it (toolbar title is
  centred in 56px).

A widget test computes the ground at y = 10 — the specular's outer edge, the
brightest point any glyph can sit on — and asserts ≥4.5:1 for both tokens, so
neither the alpha nor the falloff can drift.

`GlassPanel` must not alter semantics (no `ExcludeSemantics`), must render its
child identically when `disableAnimations` is on (blur is not motion), and
must keep clipping its child to the radius.

### 4.2 The floating navbar

All in `lib/screens/root_shell.dart`, narrow layout only. The wide
`NavigationRail` keeps its own (already animated) indicator and gains the flat
glass form: it sits *beside* the content rather than over it, so a
`BackdropFilter` there would only blur the scaffold background.

**Geometry** (constants in `AppLayout`):

| constant | value | note |
|---|---|---|
| `navBarHeight` | `60 → 76` | capsule height |
| `navBarLift` | `10` (new) | air between the capsule and the physical bottom — the bar's own bottom padding |
| `navBarAddOverhang` | `10` (new) | how far the Add disc rises above the capsule; also the bar's top padding, so the disc never overflows the bar's layout box |
| `navBarSideMargin` | `16` (new) | air on the left and right |
| `navBarClearance` | `16` (new) | air above the whole bar widget, added by the shell |
| `addButtonSize` | `56` (unchanged) | diameter of the Add disc |

```dart
/// Distance from the physical bottom to the top of the whole bar widget:
/// lift + capsule + the room the raised Add disc needs above it, plus the
/// system gesture inset.
///
/// Reads `viewPadding`, never `padding`. The shell runs `extendBody: true`,
/// and Scaffold *replaces* `MediaQuery.padding.bottom` inside the body with
/// the bar's own height — reading `padding` here would count the bar twice
/// and park anything positioned from this figure ~96px too high. `viewPadding`
/// is the raw system inset, and Scaffold does not rewrite it.
static double floatingBarTopOf(BuildContext context) =>
    navBarLift + navBarHeight + navBarAddOverhang +
    MediaQuery.viewPaddingOf(context).bottom;
```

The bar widget is built with nothing overflowing, so no clip can surprise it:

```dart
SafeArea(                                   // absorbs the gesture inset
  top: false,
  child: Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 10),   // side margin + lift
    child: SizedBox(
      height: 76 + 10,                      // capsule + Add overhang
      child: Stack(children: [
        Positioned(top: 10, left: 0, right: 0, height: 76,
                   child: GlassPanel(tone: strong, form: blur,
                                     borderRadius: 38, blur: 24, ...)),
        Positioned(top: 0, left: 0, right: 0, height: 56,
                   child: Center(child: _AddButton(...))),   // the disc
      ]),
    ),
  ),
)
```

so it reports a height of `10 + 76 + 10 + gesture inset` and touches no edge:
16px of air on both sides, 10px below, 10px of disc room above. The Add disc
sits at `top: 0` of the stack, i.e. exactly at the bar widget's top edge, and
its lower 46px fall inside the capsule — it breaks the material without ever
overflowing the layout box, so `bottomWidgetsHeight` (and therefore the body's
inset) stays predictable.

Measured from the physical bottom (inset `i`):

| edge | y |
|---|---|
| capsule bottom | `i + 10` |
| capsule top | `i + 86` |
| Add disc top | `i + 96` |
| bar widget top | `i + 96` |
| scrollable content bottom | `i + 112` (bar top + `navBarClearance`) |

so content clears the Add disc by 16px and the capsule by 26px — no overlap
at any inset.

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
  `SafeArea(top: false)`, which absorbs the framework's bar-height padding;
  the shell's 16px then sits on top, so the last row stops 16px above the
  raised Add disc. `HomeScreen` is the only tab without a `SafeArea` today and
  gains one — without it its `ListView` would receive no padding at all and
  would run straight under the capsule.
- `MapScreen` stays full-bleed and is the one tab the shell does **not** pad.
  Its floating place card is `Positioned`, which ignores `MediaQuery`, so it
  sets `bottom: AppLayout.floatingBarTopOf(context) + navBarClearance`
  explicitly — the same figure the scrollable tabs arrive at by a different
  route.
- `pageBottomPad` (32) is unchanged for every non-shell screen.

The invariant, asserted by a test: for any scrollable tab, the gap between the
last item's bottom edge and the Add disc's top edge is ≥ `navBarClearance`, and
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
- **Add**: a 56px white disc (`AppColors.action`) in the centre slot, drawn in
  the bar's `Stack` **outside** the glass `ClipRRect` and pushed 10px above the
  capsule's top edge — the one element allowed to escape the material. Because
  the bar reserves that 10px as its own top padding, the disc never overflows
  the bar's layout box, so `bottomWidgetsHeight` (and therefore the body's
  inset) stays predictable. Keeps the semantic label `Add a spot`, opens
  `SubmitScreen` exactly as today.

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

**The rule applied to every candidate: a `BackdropFilter` only earns its cost
if live content scrolls behind it.** Each row below was checked for that, and
the surfaces that fail the check are listed afterwards with the reason, so a
later reader does not "fix" them by adding a blur that cannot change a pixel.

| surface | file | form / tone |
|---|---|---|
| Home hero search pill — its own comment calls it "one frosted pill sitting on the photo", but it is only a `0x1FFFFFFF` fill with no blur | `screens/home_screen.dart:292-320` | blur / subtle (its label sits on its own fill) |
| Spot detail sticky action bar (`_StickyBar`) — appears only once the hero has scrolled away, so it always has photography behind it | `screens/spot_detail_screen.dart:360-434` | blur / strong (the spot title sits on it) |
| Map circular controls (`_MapControl`, 3 call sites) | `screens/map_screen.dart:1038-1092` | migrate onto `GlassIconButton`, gaining an optional `loading` flag and an optional `shadows` so the map's drop shadow survives — today it hand-rolls `ClipOval → BackdropFilter(22)` and is the last blur in the app defined outside `glass.dart`. Its fill moves from `0x29FFFFFF` to `GlassIconButton`'s `0x3D0A0A0B`: a deliberate darkening that lifts icon contrast over bright map tiles |
| Bottom sheets (9 call sites: settings ×2, map sort, location prompt ×2, report, edit spot, edit profile, update) | `theme bottomSheetTheme` | theme — gains `side: BorderSide(color: AppColors.glassBorder)`, which it has none of today |
| Dialogs (6: account gate ×2, change password, delete account, reset password, delete spot) | `theme dialogTheme` | theme — existing `hairline` side moves to `glassBorder` |
| Snackbars | `theme snackBarTheme` | theme — existing `hairline` side moves to `glassBorder` |

**Already glass — no work, verified:** the map search field (`GlassPanel`,
`map_screen.dart:664`), the map sort control (`GlassIconButton`, `:723`), the
map place card (`GlassPanel`, `:1171`), the spot detail bottom action bar
(`GlassPanel`, `spot_detail_screen.dart:1285`), and both auth surfaces
(`auth_screen.dart:210,253`).

**Deliberately not glassed, and why:**

- **Submit modal app bar, back button and step chip** (`submit_screen.dart:576-624`)
  — the body is inside a `SafeArea` below a reserved app bar, so nothing
  scrolls behind it; it sits on flat `AppColors.background`. A blur there
  samples one solid colour.
- **Map filter chips** (`map_screen.dart:808-849`) — each already carries an
  `0xD90F0F11` fill, which is the same 85%-opaque dark the strong tone derives,
  and there are up to eight of them in one row. One `BackdropFilter` per chip
  would put eight live blurs on screen for no visible difference.
- **Search screen field** (`search_screen.dart:84-111`) — its fill comes from
  the theme at `AppColors.scrim` (`0xF215171B`, 95% opaque) over flat
  background. Glassing it would mean changing `inputDecorationTheme`, which
  would restyle every text field in the app including sign-in.

**Why the overlays are themed rather than wrapped.** A sheet's surface *is*
its theme entry, and wrapping its body in `GlassPanel` would fight three things
the sheet owns:

1. the Material's `shape` clips the body to the rounded top, so a child with
   its own radius either double-rounds or notches the bottom screen corners;
2. `showDragHandle` draws the handle as a **sibling above** the builder's
   child — it would land outside the glass, on the transparent backdrop, with a
   seam beneath it;
3. `isScrollControlled` sheets (edit spot at 85% of screen height) size
   themselves, and another surface widget in the chain perturbs that.

And `GlassForm.flat` was never going to blur behind them anyway: the modal
barrier already dims the page, and a blur behind a flat barrier changes no
pixel. So the material reaches overlays **at the token level** — every overlay
surface carries the same `glassBorder` rim as the navbar, over the existing
`surfaceElevated` ground. One line per theme entry, no call site touched, no
flow at risk.

**Recorded trade-off:** overlays do not get the specular edge. The rim, the
ground and the drag handle carry the material there; the specular stays on the
surfaces `GlassPanel` actually builds.

The three entries are `AppTheme.dark` lines 111–141.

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
- opened by a new shared helper, extracted from today's `_openRepository` so
  the two rows cannot drift:

```dart
Future<void> _openExternal(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      messenger.showSnackBar(SnackBar(content: SelectableText(uri.toString())));
    }
  } catch (_) {
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(content: SelectableText(uri.toString())));
  }
}
```

  Repository keeps its exact current behaviour; the failure surface is a
  `SelectableText` SnackBar, not a clipboard write — the same thing
  `_openRepository` does today.

## 5. Data and dependencies

- No new packages, no new preferences, no new network calls.
- `AppLayout`: `navBarHeight` changes value, four constants are added
  (`navBarLift`, `navBarAddOverhang`, `navBarSideMargin`, `navBarClearance`)
  and one context-aware helper (`floatingBarTopOf`).
- `GlassPanel`: two new enums plus two defaulted parameters. `GlassIconButton`:
  two new optional parameters (`loading`, `shadows`).
- `AppInfo`: one new getter (`sitePage`) plus one optional build-time define,
  `SITE_URL` (default: derived from `GITHUB_REPO`).
- `AppColors.glassScrim`: value changes from `0xB308090B` to `0xD908090B`
  (§4.1); it is currently declared and never read, so nothing else moves.

## 6. Error handling

| Failure | Behaviour |
|---|---|
| Website link cannot be opened | URL shown in a SnackBar as `SelectableText`, exactly as the repository row does today |
| Reduced motion enabled | all new animation durations become zero; indicator appears in place; nothing becomes unreachable |
| Very small viewport (<360dp wide) | the capsule's inner width is the viewport minus 32px; five `Expanded` slots share it and labels ellipsize rather than wrap, so nothing overflows |
| Bright content under the bar | strong tone guarantees AA (§4.1), enforced by a test |
| Publish failures | unchanged — 1.0.36 already surfaces the backend reason |

## 7. Testing and verification

**Updated**

- `test/nav_bar_test.dart` — delete only *"the add button steps aside while a
  spot card is open"* (line 60; the behaviour is intentionally gone). Keep the
  other four by name: *"the add action is present on every tab"* (24),
  *"tapping add opens the submit flow"* (39), *"the selected tab exposes
  semantics"* (48), *"the wide rail also exposes the add action"* (80) — all
  four survive because `Add a spot` and the tab labels are preserved. Add:
  the bar contains a `BackdropFilter`; `Add a spot` is inside the bar and there
  is no `FloatingActionButton` in the tree; and the clearance invariant —
  measure the last item of a scrollable tab and the Add disc from real
  laid-out rectangles and assert the gap is ≥ `navBarClearance`, so both
  double-padding (a large gap) and under-padding (content tucked under the
  glass) fail.
- `test/settings_screen_test.dart` — add a test that the *Website* row exists
  and resolves to `AppInfo.sitePage`. The existing *"guest settings expose an
  honest account state and legal docs"* (line 61) scrolls with a fixed delta
  of 280 to `Privacy Policy`; a row added above it must not break that, so it
  is re-run as the regression guard rather than edited.
- `test/design_system_test.dart` — add: strong-tone glass clears 4.5:1 for
  both `textPrimary` and `textSecondary` measured at y = 10 (the specular's
  outer edge, the brightest point a glyph can reach), computed from the real
  token values rather than hard-coded; `navBarHeight`, `navBarLift`,
  `navBarAddOverhang`, `navBarSideMargin` and `navBarClearance` hold their
  specified values, so a drift in any of them fails loudly rather than silently
  opening a gap or closing one; and `bottomSheetTheme`, `dialogTheme` and
  `snackBarTheme` all carry a `glassBorder` side, so an overlay cannot quietly
  lose the rim that is the whole of its glass treatment (§4.4).
- `test/responsive_smoke_test.dart`, `test/flows_smoke_test.dart` — expected
  to pass unchanged: they tap `find.bySemanticsLabel('Add a spot')` and
  `find.text(tab).last`, and both survive. If either fails, the regression is
  in the bar's labels or semantics, not in the test.

**New**

- `test/glass_panel_test.dart` —
  - `GlassForm.flat` builds no `BackdropFilter` while `blur` does;
  - `GlassTone.strong` renders a flat `glassScrim` fill and no white gradient
    while `subtle` keeps the existing gradient;
  - the specular edge is painted and has faded to zero by y = 10;
  - child semantics survive (no `ExcludeSemantics`);
  - reduced-motion keeps the control interactive;
  - **the isolation guard:** reading `lib/`, assert no file other than
    `lib/widgets/glass.dart` contains `BackdropFilter`. This is the regression
    guard for acceptance criterion 4 — a future screen that hand-rolls a blur
    fails the suite instead of quietly forking the material. It is added last,
    once `_MapControl` has been migrated, because it fails until then.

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
4. `GlassPanel` is the only place a `BackdropFilter` is opened: it supplies
   the bar, the home hero pill, the sticky bar and the wide rail, and no
   surface outside `lib/widgets/glass.dart` opens one — `_MapControl` in
   `map_screen` is migrated to `GlassIconButton` to get there. Overlays take
   the same material through `glassBorder` in the theme (§4.4). The existing
   call sites in `auth_screen`, `spot_detail_screen` and `map_screen` keep
   compiling and keep their current appearance apart from the specular edge.
5. Every new animation is spring/settle based and disappears under
   reduced-motion without removing any control.
6. Settings links to `https://0x-shadow.github.io/PhotoSpots/` (or the fork's
   own site), with the same selectable-URL fallback the repository row uses.
7. `flutter analyze` clean, all tests green, web release builds.
