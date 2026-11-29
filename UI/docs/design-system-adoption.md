# Adopting the Jezaku design system (JzDS)

The shared design system lives in [`andalus-ai/jezaku-ds`](https://github.com/andalus-ai/jezaku-ds)
(package `jezaku_ds`: tokens, Material 3 themes, `JzButton`, `JzCard`, `JzBadge`,
`JzTextField`, `JzEmptyState`). This page records how the end-user app consumes
it and what is still to do. See [design-system-and-ux.md](design-system-and-ux.md)
for the UX standards the tokens serve.

## Dependency

`UI/jezaku/pubspec.yaml` takes `jezaku_ds` as a git dependency **pinned to a
reviewed commit** (`3159d82`), as the design system's own adoption plan
requires. Bump the `ref` deliberately, after reading the design system's
changes; do not point it at a branch.

## The `material_ui` type split

The app imports `package:material_ui/material_ui.dart` (see the import
convention in `AGENTS.md`). `jezaku_ds` is written against
`package:flutter/material.dart`. Flutter treats these as **different types**
with identical names, so:

- `JzTheme.light()` returns a `flutter/material` `ThemeData` and cannot be given
  to the app's `MaterialApp`.
- `JzThemeTokens` is a `flutter/material` `ThemeExtension` and cannot be added
  to the app's `ThemeData.extensions`.
- Anything built only from `Color`, `double` and other `dart:ui`/Dart values
  (`JzColors`, `JzSpacing`, `JzRadius`, `JzElevation`, `JzTypography`) crosses
  the boundary freely.
- `jezaku_ds` widgets (`JzButton`, …) read `Theme.of(context)` from
  `flutter/material`; inside a `material_ui` app they only see the right theme
  through `MaterialUiCompatibilityBridge`, which Flutter documents as a
  temporary, deprecated aid.

The durable fix is for `jezaku_ds` to migrate to `material_ui` itself (a change
in that repository). Until then the app adopts the design system through the
values that cross cleanly.

## What is adopted (slice 1)

| Area | How |
| --- | --- |
| Seed colour | `JejakuTheme` uses `JzColors.seed` (previously `0xFF6366F1`, now `0xFF5146D8`). This is a visible brand-colour change. |
| Shape / elevation | FAB, card and input shapes use `JzRadius`; elevations use `JzElevation`; input padding uses `JzSpacing`. |
| Card and input themes | Same as `JzTheme`: flat bordered cards, filled inputs with a subtle surface and focus ring. |
| Status colours | `JezakuStatusColors` (a `material_ui` `ThemeExtension`) exposes `success`, `warning`, `danger`, `info`, `surfaceSubtle` and `border`, read from `JzTheme` so light/dark values never fork. Use `JezakuStatusColors.of(context)` — never a raw hex — and pair colour with text or an icon. |

### Screens migrated to status colours

| Screen / widget | Change |
| --- | --- |
| `ARWallCard` | Public/Group badge uses `success`/`warning` (was `Colors.green`/`orange`); the label colour is chosen with `JezakuStatusColors.onColor` because dark-theme status colours are light. The active-wall dot uses `success` and now has an "Active wall" semantic label. |
| Parent dashboard | The "Request" chip on a child uses a tinted `warning` (was `Colors.orange.shade100`, which glared in dark theme). |

### Corner radii

Every `BorderRadius.circular(<4|8|12|16|24|999>)` literal in library files now
reads `JzRadius.xs/sm/md/lg/xl/pill` (64 sites, 32 files). Values are
unchanged, so this slice should look identical. Left as literals: off-scale
values (3, 5, 6, 14, 18, 99), `part of` files (they need the owning library to
import `jezaku_ds`), and `ar_viewer_screen.dart` (at its size-guard ceiling).
`test/design_token_usage_guard_test.dart` fails if a new on-scale literal
appears in a non-exempt file.

### Spacing

Padding and gaps on the scale (2, 4, 8, 12, 16, 24, 32, 48) read
`JzSpacing.xxs … xxxl` in `EdgeInsets.all/symmetric/only` and in lone
`SizedBox(width:|height:)` gaps (430 sites, 68 files; values unchanged). Not
touched: off-scale values (3, 5, 6, 7, 10, 14, 20 …), `EdgeInsets.fromLTRB`,
any `SizedBox` that sets both dimensions or has a child (those are sizes, not
spacing), `part of` files, and `ar_viewer_screen.dart`. The guard test covers
spacing as well as radii.

### Type sizes

`fontSize:` literals on the scale (11, 12, 14, 16, 20, 28, 36) read
`JzTypography.caption/label/body/bodyLarge/title/headline/display` (80 sites,
31 files; values unchanged). Off-scale sizes (9, 10, 13, 15, 18, 19, 24, 26, 30)
are left: many are dense AR/HUD labels where the right answer may be a new
token or a theme text style, not a snap to the nearest step. `part of` files and
`ar_viewer_screen.dart` are exempt as for radii and spacing, and the guard test
covers font sizes too. The design system exposes only a size scale, not text
styles, so weights and colours remain the app's.

Deliberately **not** migrated: colours drawn over the camera, AR or minimap
imagery (`camera_*`, minimap legend, `anchor_media_pill` overlay), where
contrast against live video is the constraint, not the theme; the like-heart
red; the my-location dot. Revisit once the HUD has its own overlay tokens.

`test/app_theme_test.dart` asserts the app's colour scheme equals
`JzTheme`'s for the same brightness and that the status colours mirror
`JzThemeTokens`, so drift from the design system fails CI.

## Not yet done

- Migrating the remaining screens from raw colours/paddings to
  `JezakuStatusColors`, `JzSpacing` and `JzRadius` (per feature, one PR each).
- Using `JzButton` / `JzCard` / `JzBadge` / `JzTextField` / `JzEmptyState`
  directly (blocked on the type split above: either `jezaku_ds` moves to
  `material_ui`, or the app wraps in `MaterialUiCompatibilityBridge`).
- Contrast review: the design system states formal contrast review is pending.
- Spatial/AR overlays: `jezaku_ds_ar` is planned but does not exist yet; AR HUD
  widgets stay in the app.
- `pubspec.lock` must be regenerated (`flutter pub get`) and committed.

## Validation status

Not run locally: the authoring environment has no Flutter SDK. Verify with
`flutter pub get`, `flutter analyze`, `flutter test`, then compare light and
dark themes on a physical device (cards, text fields, FAB, navigation bar,
dialogs, and any screen with status colours) because the card/input/seed
changes alter the look of every screen.
