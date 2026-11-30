# Adopting the Jezaku design system (JzDS)

The shared design system lives in [`andalus-ai/jezaku-ds`](https://github.com/andalus-ai/jezaku-ds)
(package `jezaku_ds`: tokens, Material 3 themes, `JzButton`, `JzCard`, `JzBadge`,
`JzTextField`, `JzEmptyState`). This page records how the end-user app consumes
it and what is still to do. See [design-system-and-ux.md](design-system-and-ux.md)
for the UX standards the tokens serve.

## Dependency

`UI/jezaku/pubspec.yaml` takes `jezaku_ds` as a git dependency **pinned to a
reviewed commit** (`954a952`), as the design system's own adoption plan
requires. Bump the `ref` deliberately, after reading the design system's
changes; do not point it at a branch.

## The `material_ui` type split (resolved)

`package:material_ui` and `package:flutter/material.dart` define **distinct**
types with the same names (Flutter's migration guide: "values from
`package:flutter/material.dart` cannot be assigned to parameters expecting
types from `package:material_ui`"). The end-user app uses `material_ui`; until
`jezaku-ds` #4, `jezaku_ds` used `flutter/material.dart`, so `JzTheme` and
`JzThemeTokens` could not be installed on the app's `MaterialApp`, and the app
carried a bridge (`JezakuStatusColors`) that copied token values.

`jezaku-ds` now builds on `material_ui`, so:

- `JejakuTheme` is `JzTheme.light()/dark()` plus app chrome via `copyWith`;
- `JzThemeTokens.of(context)` is read directly (the bridge is deleted);
- `Jz*` widgets read the same `Theme` as the rest of the app.

Rule for contributors: import Material from `package:material_ui` in both
repositories. **The admin app has not migrated** — it still imports
`package:flutter/material.dart` and is pinned to the pre-migration design
system until it does (see "Not yet done").

## What is adopted (slice 1)

| Area | How |
| --- | --- |
| Seed colour | `JejakuTheme` uses `JzColors.seed` (previously `0xFF6366F1`, now `0xFF5146D8`). This is a visible brand-colour change. |
| Shape / elevation | FAB, card and input shapes use `JzRadius`; elevations use `JzElevation`; input padding uses `JzSpacing`. |
| Card and input themes | Same as `JzTheme`: flat bordered cards, filled inputs with a subtle surface and focus ring. |
| Status colours | `JzThemeTokens` (installed by `JzTheme`; read with `JzThemeTokens.of(context)`) exposes `success`, `warning`, `danger`, `info`, `surfaceSubtle` and `border`, from the design system, so light/dark values never fork. Use `JzThemeTokens.of(context)` — never a raw hex — and pair colour with text or an icon. |

### Screens migrated to status colours

| Screen / widget | Change |
| --- | --- |
| `ARWallCard` | Public/Group badge uses `success`/`warning` (was `Colors.green`/`orange`); the label colour is chosen with `readableOn` (`lib/app/theme/readable_on.dart`) because dark-theme status colours are light. The active-wall dot uses `success` and now has an "Active wall" semantic label. |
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

## Components adopted

- `JzEmptyState`: moderation queue, memory search, notifications, calibration
  review, wall filter and the sync queue (filtered and all-synced). Titles,
  messages and actions are unchanged; icons are now 40px `onSurfaceVariant`
  (were 44-56px primary/outline). The notification "Show all" action is a
  `JzButton` (an `ElevatedButton`, not a `FilledButton`).
- `JzButton`: memory empty state, notification empty state.
- `JzTextField`: all 18 app text fields (sign-in, profile, parent dashboard,
  wall dialogs, search, messages, comments, publish caption, diagnostics
  search). Fields now share the theme's input shape and fill instead of a
  default 4px `OutlineInputBorder`; the diagnostics search field is no longer
  `isDense`. Needed `autofocus`, `autocorrect`, `autofillHints`, `minLines`,
  `showCounter` and friends, added to `JzTextField` in jezaku-ds #7.
- Still hand-built: the top-aligned empty states inside lists (saved posts,
  filtered calibration), `MemoryEmptyState` (adds scrolling and a combined
  semantics label that `JzEmptyState` lacks) and the AR overlays.

## Not yet done

- Migrating the remaining screens from raw colours/paddings to
  `JzThemeTokens`, `JzSpacing` and `JzRadius` (per feature, one PR each).
- Using `JzButton` / `JzCard` / `JzBadge` / `JzTextField` / `JzEmptyState`
  where screens still hand-build equivalents (now possible: same `material_ui`
  types).
- Admin app: migrated to `material_ui` (all `lib`/`test` imports) with the
  `jezaku_ds` pin bumped to the `material_ui` build; it no longer depends on
  `alhambra_ui` (its only use was the light theme's focus ring and input
  padding, now in `lib/theme/admin_theme.dart`). Admin still keeps its own
  operator palette rather than `JzTheme`; adopting JzDS tokens/components in
  admin is a separate slice.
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
