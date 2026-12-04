# Floating Glass Chrome Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the bottom bar as a floating glass capsule with Add inside it, give the app's remaining live-content surfaces one glass material, and link the GitHub Pages site from Settings.

**Architecture:** One existing primitive (`GlassPanel` in `lib/widgets/glass.dart`) gains a *tone* (contrast guarantee) and a *form* (blur or flat), and becomes the only place a `BackdropFilter` is opened. The shell's bar moves from an opaque edge-flush strip to a detached capsule under `extendBody: true`, which is what lets content scroll behind glass; the body learns where the bar is from `MediaQuery.padding.bottom`, which Flutter *replaces* rather than adds.

**Tech Stack:** Flutter / Dart, `flutter_test`, existing deps only (`provider`, `url_launcher`, `flutter_map`, `latlong2`, `shared_preferences`). Glass is `dart:ui`'s `ImageFilter.blur` — no new package.

**Spec:** `docs/superpowers/specs/2026-12-04-glass-chrome-design.md` — the plan argues from the spec; read both.

## Global Constraints

Every task's requirements include these; values are copied from the spec.

- **No new dependencies.** No new package, preference or network call.
- **Dark only.** No light mode. No hide-on-scroll bar.
- **No content reordering.** The only layout changes in the whole plan are the shell's bar geometry and the bottom inset the shell owns (§4.2).
- **Geometry (exact):** `navBarHeight = 76`, `navBarLift = 10`, `navBarAddOverhang = 10`, `navBarSideMargin = 16`, `navBarClearance = 16`, `addButtonSize = 56`.
- **Glass tokens (exact):** `glassScrim` becomes `0xD908090B` (was `0xB308090B`); the specular edge uses `glassHighlight` (`0x59FFFFFF`) and reaches zero by **y = 10px**.
- **Contrast:** `textPrimary` and `textSecondary` must clear **4.5:1** on strong-tone glass in the worst case (pure white content underneath). Proven figures: 12.50:1 and 4.69:1.
- **Tap targets:** every destination ≥ `AppLayout.minTapTarget` (48).
- **Reduced motion:** every new animation must vanish under `MediaQuery.disableAnimationsOf(context)` while every control stays usable.
- **One blur:** only `lib/widgets/glass.dart` may contain the token `BackdropFilter`.
- **Semantics preserved exactly:** `Add a spot`, `Home`, `Map`, `Saved`, `Profile`. Tests and flows depend on these strings.
- **Gate (every task ends green):** `flutter analyze` → `flutter test`.
- **Final gate:** `flutter analyze` → `flutter test` → `flutter build web --release` → `flutter build apk --debug`.

## Review Focus

Six conditions the spec implies that are most likely to bite a person using the app. Each is pinned by a test in the task named.

1. **The system gesture inset varies** — 0 on web, ~24–34 on Android, 34 on iOS. The bar's own height and the body's inset both include it; if they disagree, content tucks under the glass on one platform only. → pinned in **Task 2** by the geometric clearance test run at both inset 0 and inset 34.
2. **Double-counting the bar height** — with `extendBody: true` Flutter *replaces* `MediaQuery.padding.bottom`, it does not add to it. Adding the bar height again leaves a dead gap of ~96px above every tab. → pinned in **Task 2** by asserting the shell's padding is *exactly* `navBarClearance`, not `navBarClearance + barHeight`.
3. **`padding` vs `viewPadding` inside the extended body** — the same rewrite that makes (2) safe makes `MediaQuery.padding.bottom` *wrong* for anything that wants the raw system inset: inside the body it now reports the bar's height, not the gesture bar's. `floatingBarTopOf` must read `viewPadding`, or the map's place card sits ~96px above where it belongs. → pinned in **Task 2** by asserting `floatingBarTopOf` against `viewPaddingOf`, and by the card's own placement in Step 7.
4. **Reduced motion** — the spring indicator and the bar entrance must disappear without making Add or any destination unreachable. → pinned in **Task 3**.
5. **Contrast over bright photography** — the bar's inactive labels are `textSecondary` sitting on glass while white content scrolls beneath. Any added white (including a longer specular falloff) breaks it. → pinned in **Task 1** by computing the composite from the real tokens.
6. **A fork's site URL** — `sitePage` is derived from `GITHUB_REPO`, so a fork must point at its own site, not `0x-shadow`'s. → pinned in **Task 4**.

---

### Task 1: GlassPanel tone, form and specular edge

**Files:**
- Modify: `lib/widgets/glass.dart` (class `GlassPanel` lines 11–79, `GlassIconButton` lines 82–135)
- Modify: `lib/theme/app_theme.dart:36` (`AppColors.glassScrim`)
- Create: `test/glass_panel_test.dart`

**Interfaces:**
- Consumes: `AppColors.glassFillStrong`, `glassBorder`, `glassHighlight`, `glassScrim`, `AppShadows.floating`, `AppColors.textPrimary`, `textSecondary` — all already exist.
- Produces (later tasks rely on these exact names):
  - `enum GlassTone { subtle, strong }`
  - `enum GlassForm { blur, flat }`
  - `GlassPanel({ required Widget child, double borderRadius = 24, double blur = 26, EdgeInsetsGeometry? padding, EdgeInsetsGeometry? margin, Color? tint, Color? borderColor, List<BoxShadow>? shadows, GlassTone tone = GlassTone.subtle, GlassForm form = GlassForm.blur })`
  - `static const double GlassPanel.specularHeight = 10.0;`
  - `static double GlassPanel.specularOpacityAt(double y)` — the specular's opacity `y` px below the rim; 0 at and beyond `specularHeight`. The widget builds its gradient from this same function.
  - `GlassIconButton({ required IconData icon, required String semanticLabel, required VoidCallback onTap, double size = 44, double iconSize = 20, bool filled = false, bool loading = false, List<BoxShadow>? shadows })`

- [ ] **Step 1: Write the failing test**

Create `test/glass_panel_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photospot/theme/app_theme.dart';
import 'package:photospot/widgets/glass.dart';

Color _over(Color top, Color bottom) {
  final a = top.a;
  return Color.fromARGB(
    255,
    (a * top.r + (1 - a) * bottom.r * 255).round(),
    (a * top.g + (1 - a) * bottom.g * 255).round(),
    (a * top.b + (1 - a) * bottom.b * 255).round(),
  );
}

double _luminance(Color c) => // standard WCAG relative luminance
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

double _lin(double v) =>
    v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055).pow(2.4);

double _contrast(Color a, Color b) {
  final (hi, lo) = _luminance(a) > _luminance(b)
      ? (_luminance(a), _luminance(b))
      : (_luminance(b), _luminance(a));
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  testWidgets('flat form opens no BackdropFilter while blur does', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: GlassPanel(form: GlassForm.flat, child: SizedBox())),
    ));
    expect(tester.widgetList(find.byType(BackdropFilter)), isEmpty);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: GlassPanel(form: GlassForm.blur, child: SizedBox())),
    ));
    expect(tester.widgetList(find.byType(BackdropFilter)), hasLength(1));
  });

  testWidgets('strong tone paints a flat scrim and drops the white gradient', (tester) async {
    Future<BoxDecoration> decoOf(GlassTone tone) async {
      const key = Key('panel');
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: GlassPanel(key: key, tone: tone, child: const SizedBox())),
      ));
      final fill = tester.widget<Container>(find.descendant(
        of: find.byKey(key),
        matching: find.byType(Container),
      ).first);
      return fill.decoration! as BoxDecoration;
    }

    final strong = await decoOf(GlassTone.strong);
    expect(strong.color, AppColors.glassScrim);
    expect(strong.gradient, isNull, reason: 'a gradient over the scrim breaks AA');

    final subtle = await decoOf(GlassTone.subtle);
    expect(subtle.color, isNull);
    expect(subtle.gradient, isNotNull, reason: 'subtle keeps today’s fill');
  });

  testWidgets('the specular is lit at the rim and gone by specularHeight', (tester) async {
    const key = Key('panel');
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: GlassPanel(
        key: key,
        child: SizedBox(width: 120, height: 76),
      )),
    ));
    final specular = tester
        .widgetList<Positioned>(find.descendant(of: find.byKey(key), matching: find.byType(Positioned)))
        .where((p) => p.height == GlassPanel.specularHeight);
    expect(specular, hasLength(1), reason: 'exactly one specular box, 10px tall');
    expect(GlassPanel.specularOpacityAt(0), greaterThan(0));
    expect(GlassPanel.specularOpacityAt(GlassPanel.specularHeight), 0);
  });

  testWidgets('child semantics survive GlassPanel', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: GlassPanel(
        child: Semantics(button: true, label: 'Inside the glass', child: SizedBox(width: 48, height: 48)),
      )),
    ));
    expect(find.bySemanticsLabel('Inside the glass'), findsOneWidget);
  });

  testWidgets('a glass control stays usable under reduced motion', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(
          body: GlassIconButton(
            icon: Icons.my_location_rounded,
            semanticLabel: 'Go to my location',
            onTap: () => tapped = true,
          ),
        ),
      ),
    ));
    await tester.tap(find.bySemanticsLabel('Go to my location'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('both text tokens clear 4.5:1 at the brightest point a glyph can reach', () {
    final ground = _over(AppColors.glassScrim, const Color(0xFFFFFFFF));
    expect(_contrast(AppColors.textPrimary, ground), greaterThanOrEqualTo(4.5));
    expect(_contrast(AppColors.textSecondary, ground), greaterThanOrEqualTo(4.5));
  });
}
```

Fill in nothing else — every body above is complete. `_over` composites
`glassScrim` at its own alpha over pure white: the spec's worst case, the
brightest ground any glyph under the bar can sit on. The specular assertions
live in their own test so a falloff change cannot silently pass by moving the
ground darker.

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/glass_panel_test.dart`
Expected: **compile error** — `GlassTone`, `GlassForm`, `specularHeight` and `specularOpacityAt` are undefined, and `GlassPanel` has no `tone`/`form` parameters.

- [ ] **Step 3: Change `AppColors.glassScrim` to `0xD908090B`**

In `lib/theme/app_theme.dart:36`. Nothing else reads it today (verified), so this cannot regress anything on its own.

- [ ] **Step 4: Implement the two enums, the two parameters and the specular edge in `lib/widgets/glass.dart`**

- Add `enum GlassTone { subtle, strong }` and `enum GlassForm { blur, flat }`.
- Add `tone` and `form` to `GlassPanel`'s constructor with the defaults from the Interfaces block.
- Fill: `subtle` keeps the existing `glassFillStrong → 0x08FFFFFF` gradient; `strong` uses a **flat** `AppColors.glassScrim` with **no** gradient (the spec's §4.1 has the contrast reasoning for why the gradient must go).
- Specular: a `Positioned(top: 0, left: 0, right: 0, height: specularHeight)` box inside the `ClipRRect`, above the fill and below the child, whose gradient is `glassHighlight` → `glassHighlight.withValues(alpha: 0)`. Drive its stops from `specularOpacityAt`.
- `form: GlassForm.flat` omits the `BackdropFilter` only; everything else is identical.
- Change `GlassPanel`'s default `shadows` from the inline literal to `AppShadows.floating` — same values, one source.
- Keep `ClipRRect` around the child in both forms, and do not touch semantics.

- [ ] **Step 5: Add `loading` and `shadows` to `GlassIconButton`**

`loading: true` renders `CircularProgressIndicator(strokeWidth: 2)` in place of the icon. `shadows` wraps the control in a circle-shaped `BoxShadow` decoration **outside** the `ClipOval`, so `_MapControl`'s existing drop shadow survives the migration in Task 7. Default both to today's behaviour.

- [ ] **Step 6: Run the test to verify it passes**

Run: `flutter test test/glass_panel_test.dart`
Expected: **PASS**

- [ ] **Step 7: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green** — the six existing `GlassPanel`/`GlassIconButton` call sites (`auth_screen:210,253`, `spot_detail_screen:1285`, `map_screen:664,723,1171`) take no new arguments and are unaffected apart from gaining the specular edge.

- [ ] **Step 8: Commit**

```bash
git add lib/widgets/glass.dart lib/theme/app_theme.dart test/glass_panel_test.dart
git commit -m "Give GlassPanel a tone and a form, and light its top edge"
```

---

### Task 2: The floating glass capsule

**Files:**
- Modify: `lib/theme/app_theme.dart` (`class AppLayout`, lines 294–309)
- Modify: `lib/screens/root_shell.dart` (lines 160–178 scaffold, 198–360 `_NavBar`/`_NavItem`/`_AddButton`, 362–422 `_SideRail`)
- Modify: `lib/screens/home_screen.dart:44-46` (add `SafeArea`)
- Modify: `lib/screens/map_screen.dart:927-930` (place card `bottom`)
- Modify: `test/nav_bar_test.dart`

**Interfaces:**
- Consumes: `GlassTone`, `GlassForm`, `GlassPanel` from Task 1.
- Produces:
  - `AppLayout.navBarLift = 10.0`, `navBarAddOverhang = 10.0`, `navBarSideMargin = 16.0`, `navBarClearance = 16.0`, `navBarHeight = 76.0`, `addButtonSize = 56.0` (unchanged)
  - `static double AppLayout.floatingBarTopOf(BuildContext context)` → `navBarLift + navBarHeight + navBarAddOverhang + MediaQuery.viewPaddingOf(context).bottom`. **`viewPadding`, not `padding`:** the shell runs `extendBody: true`, and Flutter *replaces* `MediaQuery.padding.bottom` inside the body with the bar's own height — reading `padding` here would add the bar twice and park the map's card ~96px too high. `viewPadding` is the raw system inset and `Scaffold` never rewrites it.
  - `_NavBar({ required int selectedIndex, required ValueChanged<int> onSelect, required VoidCallback onAdd })` — the bar now owns Add
  - `_AddButton` is no longer a `FloatingActionButton`; it is a plain 56px disc built from `PressButton` + a circle `Container`, shared by the bar and the wide rail.

- [ ] **Step 1: Write the failing tests**

In `test/nav_bar_test.dart`, **delete** only `testWidgets('the add button steps aside while a spot card is open')` (line 60) and its now-unused `MapScreen` import. Keep the other four tests untouched.

New imports for this file: `package:photospot/screens/home_screen.dart`,
`.../saved_screen.dart`, `.../profile_screen.dart` and
`package:photospot/theme/app_theme.dart` (`RootShell` and `test_harness` are
already imported).

Add three tests (imports: `package:photospot/theme/app_theme.dart` for
`AppLayout`; `BackdropFilter` and `FloatingActionButton` come with material):

```dart
testWidgets('the bar frosts the content behind it and holds no FAB', (tester) async {
  await _pumpApp(tester);
  // Add's semantics node must sit inside the bar's glass, not in a FAB.
  expect(
    find.ancestor(of: find.bySemanticsLabel('Add a spot'),
                  matching: find.byType(BackdropFilter)),
    findsOneWidget,
  );
  expect(find.byType(FloatingActionButton), findsNothing);
});

testWidgets('the shell pads scrollable tabs by exactly navBarClearance', (tester) async {
  await _pumpApp(tester);

  final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
  expect(scaffold.extendBody, isTrue,
      reason: 'without extendBody nothing scrolls behind the glass');

  // Home, Saved and Profile each carry exactly one bottom Padding of
  // navBarClearance — not clearance + bar height, which would leave a
  // dead gap above every tab.
  for (final tab in [find.byType(HomeScreen), find.byType(SavedScreen),
                     find.byType(ProfileScreen)]) {
    final pad = find.ancestor(
      of: tab,
      matching: find.byWidgetPredicate(
        (w) => w is Padding && w.padding == const EdgeInsets.only(bottom: AppLayout.navBarClearance),
      ),
    );
    expect(pad, findsOneWidget, reason: 'wrong bottom inset above $tab');
  }

  final ctx = tester.element(find.byType(RootShell));
  expect(
    AppLayout.floatingBarTopOf(ctx),
    AppLayout.navBarLift + AppLayout.navBarHeight +
        AppLayout.navBarAddOverhang + MediaQuery.viewPaddingOf(ctx).bottom,
    reason: 'viewPadding, not padding — extendBody has already rewritten padding',
  );
});

testWidgets('content clears the floating bar at every gesture inset', (tester) async {
  for (final inset in [0.0, 34.0]) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testApp(
      home: Builder(builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: EdgeInsets.only(top: 24, bottom: inset),
          viewPadding: EdgeInsets.only(top: 24, bottom: inset),
        ),
        child: const RootShell(),
      )),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    final list = tester.getRect(find.byType(ListView).first);
    final disc = tester.getRect(find.bySemanticsLabel('Add a spot'));
    expect(
      disc.top - list.bottom,
      greaterThanOrEqualTo(AppLayout.navBarClearance),
      reason: 'inset $inset: content is tucked under the glass '
              '(gap ${(disc.top - list.bottom).toStringAsFixed(1)})',
    );
  }
});
```

`disc.top - list.bottom` is the air between the scrollable tab's content area
and the Add disc — the quantity the spec pins at ≥ `navBarClearance`. It is
measured from two real laid-out rectangles, so a wrong `extendBody`, a
double-counted inset or a dropped `SafeArea` all move one of them and fail.

The third test is the one that catches both failure modes of the inset:
`extendBody` already puts the framework's bar-height padding into
`MediaQuery.padding.bottom`, so the shell's 16px must *not* be added to it
twice, and the map's `Positioned` card ignores `MediaQuery` entirely (Task 2,
Step 7) so it must be checked from real laid-out rectangles too.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/nav_bar_test.dart`
Expected: **FAIL** — no `BackdropFilter` behind Add, `extendBody` is false, `floatingBarTopOf` is undefined.

- [ ] **Step 3: Add the geometry to `AppLayout`**

Set `navBarHeight` to `76.0` and add `navBarLift`, `navBarAddOverhang`, `navBarSideMargin`, `navBarClearance` with the spec's values, plus `floatingBarTopOf(BuildContext)`. Rewrite the `AppLayout` doc comment — it currently asserts "The tab bar is opaque and lives outside the body, so pages pad for breathing room, never to clear the bar", which this task makes false.

- [ ] **Step 4: Give `HomeScreen` a `SafeArea`**

`home_screen.dart:46` — `body: ListView(...)` becomes `body: SafeArea(top: false, child: ListView(...))`. It is the only tab without one; with `extendBody` its list would otherwise receive no bottom padding and run under the capsule. `Saved` (line 61) and `Profile` (line 33) already have one — do not touch them.

- [ ] **Step 5: Turn on `extendBody` and pad the scrollable tabs**

In `root_shell.dart`: add `extendBody: true` to the narrow `Scaffold` (line 160), and wrap each of Home, Saved, Profile in `Padding(padding: const EdgeInsets.only(bottom: AppLayout.navBarClearance))` inside `_animatedScreen`'s `IndexedStack` children. Do **not** pad `MapScreen` — it is full-bleed and sets its own inset in Step 7.

- [ ] **Step 6: Rebuild the bar**

Replace `_NavBar`'s body (currently a `DecoratedBox` + hairline) with the spec's §4.2 structure — `SafeArea(top: false)` → `Padding.fromLTRB(navBarSideMargin, 0, navBarSideMargin, navBarLift)` → `SizedBox(height: navBarHeight + navBarAddOverhang)` → `Stack` containing the capsule at `top: navBarAddOverhang` and the Add disc at `top: 0`.

- Capsule: `GlassPanel(tone: GlassTone.strong, form: GlassForm.blur, borderRadius: navBarHeight / 2, blur: 24, padding: EdgeInsets.zero, child: Row(...))` — `borderRadius` is a `double`, so it takes the value, not a `BorderRadius`.
- Row: four `Expanded(_NavItem)` around a centre `SizedBox(width: addButtonSize)` that reserves the disc's slot.
- Disc: `Center(child: _AddButton(onTap: onAdd))` in the Stack, **outside** the `GlassPanel`, so it escapes the material without overflowing the layout box.
- `_AddButton`: stop using `FloatingActionButton` (and its `heroTag`); build `Semantics(button, 'Add a spot')` → `PressButton` → circle `Container` of `addButtonSize` filled `AppColors.action` with the `Icons.add_rounded` icon and a drop shadow. This is what makes the wide rail's `leading` share the same control.
- Pass `onAdd: _openSubmit` from the shell and **delete** `floatingActionButton`, `floatingActionButtonLocation`, and the `ValueListenableBuilder` over `MapScreen.spotCardOpen`. `MapScreen.spotCardOpen` itself stays — the map screen still sets it.
- `_SideRail`: `NavigationRail(backgroundColor: Colors.transparent)` inside `GlassPanel(form: GlassForm.flat, tone: GlassTone.subtle, borderRadius: 0, padding: EdgeInsets.zero, ...)`, keeping its own indicator.

- [ ] **Step 7: Inset the map's floating place card**

`map_screen.dart:930` — replace `bottom: AppSpace.lg` with `bottom: AppLayout.floatingBarTopOf(context) + AppLayout.navBarClearance`. It is `Positioned`, so it ignores `MediaQuery` and must be told explicitly. Add the `app_theme.dart` import if absent. `floatingBarTopOf` reads `viewPadding` for the reason in the Interfaces block — do not "simplify" it to `padding`, which `extendBody` has already rewritten to the bar's height.

- [ ] **Step 8: Run the tests to verify they pass**

Run: `flutter test test/nav_bar_test.dart`
Expected: **PASS** — including the four preserved tests, because `Add a spot` and the tab labels are unchanged.

- [ ] **Step 9: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green**. `responsive_smoke_test` (taps `find.text(tab).last` at 360×780) and `flows_smoke_test` (taps `Add a spot`) must pass unchanged — if either fails, the regression is in the bar's labels or semantics, not in the test. Fix the bar.

- [ ] **Step 10: Commit**

```bash
git add lib/theme/app_theme.dart lib/screens/root_shell.dart \
        lib/screens/home_screen.dart lib/screens/map_screen.dart test/nav_bar_test.dart
git commit -m "Float the bar as a glass capsule and move Add inside it"
```

---

### Task 3: Motion — spring indicator, settle, entrance

**Files:**
- Modify: `lib/theme/app_animations.dart` (`class AppMotion`)
- Modify: `lib/screens/root_shell.dart`
- Modify: `test/nav_bar_test.dart` (and one assertion in `test/design_system_test.dart`)

**Interfaces:**
- Consumes: the bar structure from Task 2.
- Produces:
  - `static Duration AppMotion.springSettle(SpringDescription description, {double epsilon = 0.001})` — how long the simulation stays within `epsilon` of its target, **capped at 420ms**.
  - `_NavBar`'s selection indicator: a 64×34 pill (`accentSoft` fill, 1px `glassHighlight` inner border) whose horizontal position is driven by an `AnimationController` running a `SpringSimulation(mass: 1, stiffness: 300, damping: 0.85)`.

- [ ] **Step 1: Write the failing test**

In `test/design_system_test.dart` (add `import 'package:flutter/physics.dart';`
for `SpringDescription`):

```dart
test('the bar settle is springy and capped', () {
  final d = AppMotion.springSettle(
    const SpringDescription(mass: 1, stiffness: 300, damping: 0.85),
  );
  expect(d, greaterThan(Duration.zero));
  expect(d, lessThanOrEqualTo(const Duration(milliseconds: 420)));
});
```

In `test/nav_bar_test.dart`:

```dart
testWidgets('reduced motion removes the animation but keeps every control', (tester) async {
  await tester.pumpWidget(testApp(
    home: Builder(builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const RootShell(),
    )),
  ));
  await tester.pumpAndSettle();

  await tester.tap(find.bySemanticsLabel('Add a spot'));
  await tester.pumpAndSettle();
  expect(find.text('Show the spot at its best'), findsOneWidget,
      reason: 'Add stopped working under reduced motion');

  for (final tab in ['Map', 'Saved', 'Profile', 'Home']) {
    await tester.tap(find.text(tab).last);
    await tester.pump();
    expect(tester.takeException(), isNull, reason: '$tab under reduced motion');
    expect(find.bySemanticsLabel('Add a spot'), findsOneWidget,
        reason: 'Add vanished on $tab under reduced motion');
  }
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/design_system_test.dart test/nav_bar_test.dart`
Expected: **FAIL** — `springSettle` is undefined.

- [ ] **Step 3: Implement `AppMotion.springSettle`**

Evaluate the given `SpringSimulation` from t = 0 in small steps until `|x - 1| < epsilon`, return that t as a `Duration`, capped at 420ms. Reuse it for the indicator's controller duration so the animation and its stated duration cannot drift apart.

- [ ] **Step 4: Add the sliding indicator and the bar entrance**

In `_NavBar`: the indicator sits behind the icon of the selected slot and moves with the spring controller; on selection change, animate to the new slot's centre. Under `disableAnimationsOf`, set the value immediately instead of animating.

In `_RootShellState`: a one-shot 24px rise + fade over `AppMotion.layout`, played once on first build and skipped under reduced motion. Add the "settle" to the incoming screen by widening the existing `_tabScale` tween's `begin` from `0.985` to `1.012` — the existing `FadeTransition`/`ScaleTransition` already honour reduced motion by returning the bare stack.

- [ ] **Step 5: Run the tests to verify they pass**

Run: `flutter test test/design_system_test.dart test/nav_bar_test.dart`
Expected: **PASS**

- [ ] **Step 6: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green**

- [ ] **Step 7: Commit**

```bash
git add lib/theme/app_animations.dart lib/screens/root_shell.dart \
        test/nav_bar_test.dart test/design_system_test.dart
git commit -m "Settle the bar's indicator on a spring and lift it in"
```

---

### Task 4: Website link in Settings

**Files:**
- Modify: `lib/app_info.dart` (after `releasesPage`, line 54)
- Modify: `lib/screens/settings_screen.dart` (row at line 382–386; helper at line 675)
- Modify: `test/settings_screen_test.dart`

**Interfaces:**
- Consumes: `AppInfo.githubRepo`, `AppInfo.releasesPage`, `_openRepository`'s exact behaviour (lines 675–693).
- Produces:
  - `static const String AppInfo.siteUrlOverride = String.fromEnvironment('SITE_URL', defaultValue: '')`
  - `static Uri get AppInfo.sitePage`
  - `Future<void> _openExternal(BuildContext context, Uri uri)` — extracted from `_openRepository`, which then calls it.

- [ ] **Step 1: Write the failing test**

```dart
test('the site URL derives from the repository, with a SITE_URL override', () {
  expect(
    AppInfo.sitePage.toString(),
    'https://0x-shadow.github.io/PhotoSpots/',
  );
});

testWidgets('Support & About offers a Website row', (tester) async {
  await tester.pumpWidget(_app());
  await tester.pump();
  await tester.scrollUntilVisible(find.text('Website'), 240,
      scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  expect(find.text('Website'), findsOneWidget);
  expect(find.bySemanticsLabel('Website'), findsOneWidget);
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/settings_screen_test.dart`
Expected: **FAIL** — `sitePage` is undefined; no `Website` text.

- [ ] **Step 3: Implement `AppInfo.sitePage`**

Copy the spec's §4.5 snippet: return `Uri.parse(siteUrlOverride)` when it is set, otherwise derive `https://<owner-lowercased>.github.io/<repo>/` by splitting `githubRepo`. This mirrors how `releasesPage` already works, so a fork with `--dart-define=GITHUB_REPO=me/myfork` points at its own site.

- [ ] **Step 4: Extract `_openExternal` and add the row**

Move the body of `_openRepository` (lines 675–693) verbatim into `Future<void> _openExternal(BuildContext context, Uri uri)`, parameterising the `Uri`. `_openRepository` becomes `_openExternal(context, AppInfo.releasesPage)` — its behaviour must not change. Add the `Website` row to the *Support & About* `_Section`, between *Contact support* and *Repository*: `icon: Icons.language_rounded`, `label: 'Website'`, `subtitle: 'Lisbon photo spots · field guide'`, `onTap: () => _openExternal(context, AppInfo.sitePage)`.

- [ ] **Step 5: Run the tests to verify they pass**

Run: `flutter test test/settings_screen_test.dart`
Expected: **PASS** — including the existing *"guest settings expose an honest account state and legal docs"*, which scrolls to `Privacy Policy` with a fixed delta of 280. It is the regression guard for the row insertion; **do not edit it**. If it fails, the row was added in the wrong section.

- [ ] **Step 6: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green**

- [ ] **Step 7: Commit**

```bash
git add lib/app_info.dart lib/screens/settings_screen.dart test/settings_screen_test.dart
git commit -m "Link the landing page from Settings"
```

---

### Task 5: Home hero search pill

**Files:**
- Modify: `lib/screens/home_screen.dart:292-320`
- Modify: `test/widget_test.dart` (already pumps `RootShell`, line 14)

**Interfaces:**
- Consumes: `GlassPanel` (Task 1).
- Produces: nothing new — this is a substitution.

- [ ] **Step 1: Write the failing test**

New import: `package:photospot/widgets/glass.dart`.

In `test/widget_test.dart`, alongside the existing headline assertion:

```dart
expect(
  find.ancestor(of: find.bySemanticsLabel('Search photo spots'),
                matching: find.byType(GlassPanel)),
  findsOneWidget,
  reason: 'the hero pill claims to be frosted — it must actually blur',
);
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/widget_test.dart`
Expected: **FAIL** — the pill is a plain `Container`.

- [ ] **Step 3: Replace the pill's `Container` with `GlassPanel`**

`home_screen.dart:297-302`: swap the `BoxDecoration(color: Color(0x1FFFFFFF), borderRadius: 16, border: glassBorder)` for `GlassPanel(form: GlassForm.blur, tone: GlassTone.subtle, borderRadius: 16, blur: 24, padding: ...)`, keeping the `PressButton`, the 50px height and the inner `Row` exactly as they are. Add `import '../widgets/glass.dart';`. Fix the comment on line 290 — it says "one frosted pill" and today that is untrue; after this it is.

- [ ] **Step 3b: Run the test to verify it passes**

Run: `flutter test test/widget_test.dart`
Expected: **PASS**

- [ ] **Step 4: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green**

- [ ] **Step 5: Commit**

```bash
git add lib/screens/home_screen.dart test/widget_test.dart
git commit -m "Actually frost the hero search pill"
```

---

### Task 6: Spot detail sticky bar

**Files:**
- Modify: `lib/screens/spot_detail_screen.dart:378-382` (the `Container` inside `_StickyBar`)
- Modify: `test/spot_detail_test.dart`

**Interfaces:**
- Consumes: `GlassPanel` (Task 1). The file already imports `../widgets/glass.dart` (line 19).
- Produces: nothing new — this is a substitution.

- [ ] **Step 1: Write the failing test**

New import: `package:photospot/widgets/glass.dart`.

The `AnimatedOpacity` in `_StickyBar` already carries `key: const ValueKey('sticky_bar')` (line 373), so locate through it:

```dart
expect(
  find.descendant(of: find.byKey(const ValueKey('sticky_bar')),
                  matching: find.byType(GlassPanel)),
  findsOneWidget,
  reason: 'the sticky bar always has photography behind it — it must blur',
);
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/spot_detail_test.dart`
Expected: **FAIL** — `_StickyBar` uses a plain `Container` with `AppColors.background.withValues(alpha: 0.92)`.

- [ ] **Step 3: Replace the `Container` with `GlassPanel`**

`spot_detail_screen.dart:378-382`: `GlassPanel(form: GlassForm.blur, tone: GlassTone.strong, borderRadius: 0, blur: 24, ...)`. It is a full-bleed top bar, so the radius is `BorderRadius.zero`; keep the `SafeArea`, `Padding` and `Row` untouched. Drop the `Border(bottom: hairline)` — `glassBorder` supplies the rim. Strong tone because the spot title sits directly on it.

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/spot_detail_test.dart`
Expected: **PASS**

- [ ] **Step 5: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green**

- [ ] **Step 6: Commit**

```bash
git add lib/screens/spot_detail_screen.dart test/spot_detail_test.dart
git commit -m "Frost the spot detail sticky bar"
```

---

### Task 7: Migrate the map's hand-rolled controls, then lock the blur

**Files:**
- Modify: `lib/screens/map_screen.dart:1038-1092` (`_MapControl`) and its three call sites (868, 875, 889)
- Modify: `test/glass_panel_test.dart` (add the isolation guard)
- Delete: the `dart:ui as ui` import from `map_screen.dart` if it becomes unused

**Interfaces:**
- Consumes: `GlassIconButton({..., bool loading = false, List<BoxShadow>? shadows})` from Task 1.
- Produces: `_MapControl` becomes a thin alias or is removed outright; `map_screen.dart` contains no `BackdropFilter`.

- [ ] **Step 1: Write the failing guard test**

Append to `test/glass_panel_test.dart`:

```dart
test('no file outside glass.dart opens a BackdropFilter', () {
  final offenders = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('glass.dart'))
      .where((f) => f.readAsStringSync().contains('BackdropFilter'))
      .map((f) => f.path)
      .toList();
  expect(offenders, isEmpty,
      reason: 'every blur must go through GlassPanel, or the material forks');
});
```

Add `import 'dart:io';`.

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/glass_panel_test.dart`
Expected: **FAIL** with `['lib/screens/map_screen.dart']`.

- [ ] **Step 3: Rebuild `_MapControl` on `GlassIconButton`**

Replace its body with `GlassIconButton(icon: icon, semanticLabel: semanticLabel, onTap: onTap, size: 48, loading: loading, shadows: const [BoxShadow(color: Color(0x59000000), blurRadius: 16, offset: Offset(0, 6))])`. Keep the class and its three call sites so the diff stays small; the only visible change is the fill moving from `0x29FFFFFF` to `0x3D0A0A0B`, which is deliberate — it lifts icon contrast over bright map tiles.

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/glass_panel_test.dart`
Expected: **PASS**

- [ ] **Step 5: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green**. `map_share_test.dart`, `map_style_test.dart` and `hardening_test.dart` touch this screen.

- [ ] **Step 6: Commit**

```bash
git add lib/screens/map_screen.dart test/glass_panel_test.dart
git commit -m "Move the map's controls onto GlassIconButton and lock the blur"
```

---

### Task 8: Give every overlay the glass rim

**Files:**
- Modify: `lib/theme/app_theme.dart:111-141` (`dialogTheme`, `bottomSheetTheme`, `snackBarTheme`)
- Modify: `test/design_system_test.dart`

**Interfaces:**
- Consumes: `AppColors.glassBorder` (`0x26FFFFFF`).
- Produces: nothing new — three theme values change.

- [ ] **Step 1: Write the failing test**

```dart
test('every overlay carries the glass rim', () {
  final theme = AppTheme.dark;
  BorderSide? sideOf(ShapeBorder? s) => (s as RoundedRectangleBorder?)?.side;
  expect(sideOf(theme.bottomSheetTheme.shape)?.color, AppColors.glassBorder);
  expect(sideOf(theme.dialogTheme.shape)?.color, AppColors.glassBorder);
  expect(sideOf(theme.snackBarTheme.shape)?.color, AppColors.glassBorder);
});
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/design_system_test.dart`
Expected: **FAIL** — `bottomSheetTheme.shape` has no `side` at all; the other two are `AppColors.hairline`.

- [ ] **Step 3: Change the three theme values**

- `bottomSheetTheme` (line 120): add `side: const BorderSide(color: AppColors.glassBorder)` to its `RoundedRectangleBorder`.
- `dialogTheme` (line 111): change the existing `side: BorderSide(color: AppColors.hairline)` to `AppColors.glassBorder`.
- `snackBarTheme` (line 137): same change.

Leave every `backgroundColor` alone — `AppColors.surfaceElevated` stays the overlay ground. This is the whole of the overlays' glass treatment (spec §4.4 records why they are themed rather than wrapped).

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/design_system_test.dart`
Expected: **PASS**

- [ ] **Step 5: Run the whole suite**

Run: `flutter test && flutter analyze`
Expected: **all green** — `update_sheet_test.dart` (2 tests) and `settings_screen_test.dart` open these sheets and dialogs.

- [ ] **Step 6: Commit**

```bash
git add lib/theme/app_theme.dart test/design_system_test.dart
git commit -m "Carry the glass rim onto sheets, dialogs and snackbars"
```

---

### Task 9: Final gate

**Files:** none — verification only.

- [ ] **Step 1: Static analysis**

Run: `flutter analyze`
Expected: no issues.

- [ ] **Step 2: Full test suite**

Run: `flutter test`
Expected: all tests pass, including the four suites that boot `RootShell` (`nav_bar_test`, `responsive_smoke_test`, `flows_smoke_test`, `widget_test`).

- [ ] **Step 3: Web release build**

Run: `flutter build web --release`
Expected: success. This is the cheapest end-to-end compile of the whole tree.

- [ ] **Step 4: Android debug build**

Run: `flutter build apk --debug`
Expected: success.

- [ ] **Step 5: Manual pass**

Check each and stop to fix anything that fails:

- The bar floats with 16px of air at the sides, 10px below, and content visibly scrolling beneath the glass.
- The indicator springs between all four destinations; Add is one-handed reachable on every tab and no longer collides with the map's place card.
- The home hero pill, the spot detail sticky bar and the map controls read as the same material as the bar.
- Sheets, dialogs and snackbars carry the rim.
- *Website* in Settings opens `https://0x-shadow.github.io/PhotoSpots/`.
- Developer option *Remove animations* leaves everything usable.
- At 360dp wide, no label overflows the capsule.

- [ ] **Step 6: Commit anything left**

```bash
git status --short
git add -A && git commit -m "Verify the glass chrome pass" # only if there are changes
```
