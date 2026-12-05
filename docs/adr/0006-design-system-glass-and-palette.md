# ADR-0006: Design system: warm palette, liquid-glass tokens and Home start route

- **Date:** 2026-12-05
- **Status:** Accepted
- **Task:** TASK-005 (plan items #1, #2, #3)

## Context
TASK-005 restyles the whole app after product-owner feedback: a warm cream and terracotta palette taken from `docs/tasks/TASK-005/design/color-reference.jpg`, an iOS-26-like "liquid glass" look, a fixed 16:9 player with ±10 s seek on both the Import and Lesson screens, and a new Home start screen. Until now the theme was `ColorScheme.fromSeed(0xFF3F51B5)` and the lesson accent was a hard-coded red in `features/lesson`. The reference terracotta `#C4695A` fails WCAG AA as text (2.92:1 on the reference cream). Flutter has no liquid-glass API, and `BackdropFilter` is expensive. Persistence of learned words is split into TASK-006 (spec Q1), and no new packages are allowed (NFR8).

## Decision
1. **Explicit palette, no seed.** `core/theme/app_palette.dart` holds the raw light/dark constants. `AppTheme` builds a full `ColorScheme` from them (including the `surfaceContainer*` family and `inverse*`) with `surfaceTint` transparent. Widgets read only `colorScheme` or `GlassTokens`; `AppPalette*` is private to the theme layer by convention.
2. **Two tuned values** relative to the spec table (allowed by the spec, "architect may tune"):
   - light `primary` (and `accent`) **`#984536`** instead of `#9E4A3A`. `#9E4A3A` gives only 4.28:1 on the active-line tint and 4.29:1 on the brand glow; `#984536` passes 4.5:1 on every background it can sit on, so hanzi and vocabulary words pass as normal text, not only as large text.
   - dark `primaryContainer` **`#6E2E22`** instead of `#7A3426`. With `#7A3426` the dark accent `#E8A595` on the active line is 4.37:1; with `#6E2E22` it is 4.93:1.
3. **`GlassTokens` (`ThemeExtension`)** in `core/theme/glass_tokens.dart`, with the fields agreed in plan.md: `tint`, `border`, `highlight`, `blurSigma` (22), `radius` (20), `shadow`, `brand`, `accent`, `videoBackdrop` and `backgroundGradient`, plus `copyWith`/`lerp`. They are read through `Theme.of(context).glass`, which falls back to the built-in light/dark tokens when the extension is missing (test `MaterialApp`s without `AppTheme`). `accent` replaces `lessonAccentColor`.
4. **`brand` (`#C4695A`) is decorative only.** It is used for gradients and the background glow (at 8% opacity, `GlassBackground.glowOpacity`), never for text and never as a control's only boundary. Outlined buttons use `primary` for their border.
5. **Glass widgets** in `core/widgets/glass/`:
   - `GlassBackground`: gradient plus a radial brand glow behind a transparent `Scaffold`. It also provides a `BackdropGroup`.
   - `GlassSurface`: `ClipRRect` + `BackdropFilter.grouped(ImageFilter.blur)` + `GlassFill` (tint, 1 dp border, top highlight) + shadow.
   - `GlassCard`: the same look with **no blur**.
   - `GlassBottomBar`: a `GlassSurface` with rounded top corners and the bottom safe area, used as `Scaffold.bottomNavigationBar` with `extendBody: true`.
6. **Blur budget (NFR2).** At most about 3 `GlassSurface`s per screen, only on large, mostly static surfaces: the app bar, the bottom bar, the video control bar and dialogs. Repeated items (script lines, vocabulary, Home day sections, info cards) use `GlassCard`. There is no blur directly over the video texture. `.grouped` under the `BackdropGroup` of `GlassBackground` lets the engine share one backdrop read. `GlassTokens.blurSigma` is a single knob to lower the cost everywhere if the profile-mode check (plan item 12) shows jank.
7. **High-contrast fallback (NFR3).** When `MediaQuery.highContrastOf(context)` is true, `GlassSurface` and `GlassCard` render through `GlassFill(opaque: true)`: an opaque `surface` (or the opaque caller color) with a solid `outline` border, no blur, no highlight and no shadow. Flutter exposes no "Reduce Transparency" signal (plan R4), so users who rely only on that setting still see glass.
8. **Shared video widgets in `core/widgets/video/`** (plan item #4): the 16:9 frame, seek buttons, double-tap layer and pure seek clamp are used by both `clip_import` and `lesson`, and features may not import each other (ADR-0004/0005 isolation). Seek logic stays in the widget layer, since the View owns the `VideoPlayerController` (ADR-0005 §4).
9. **Routes.** `/` is `HomePage`, `/clip` is `ClipImportPage(autoPick: true)`, and `/clip/lesson` (unchanged path) is a sub-route of `/clip` with segment `lesson`. `/` and `/clip` are sibling top-level routes. Every move is a `push`, so back goes Lesson → Import → Home (AC12). `createAppRouter` defaults to `AppRoutes.home`.
10. **Home feature with persistence deferred.** `features/home` has its own pure entities `LearnedWord` / `LearnedWordsDay` (it never imports `features/lesson`). `HomePage` has no Cubit and passes `days: const []`, so it always shows the empty state with no sample data (FR7). TASK-006 adds the local DB, `LearnedWordsRepository` and `HomeCubit`, which feed `HomeView.days` without changing its API. This task adds no storage dependency.

### Contrast ratios (WCAG 2.1, AC3)
"Glass" is the composited tint over the gradient (white @ 60% over `#EEDFD3` = `#F8F2ED`; `#2A201D` @ 60% over `#1F1715` = `#261C1A`). "Glow" is the 8% brand glow over the darkest background stop (light `#EBD6C9`, dark `#2C1E1B`).

**Light**
| Foreground | Background | Ratio | Use | Pass |
|---|---|---|---|---|
| `onSurface` `#3B2A26` | `#EEDFD3` / glow `#EBD6C9` / glass `#F8F2ED` | 10.44 / 9.70 / 12.24 | body text | AA |
| `onSurfaceVariant` `#6E5B55` | `#EEDFD3` / glow / glass | 4.90 / 4.56 / 5.75 | pinyin, secondary | AA |
| `onSurfaceVariant` | `primaryContainer` `#F3D3C9` | 4.55 | pinyin on active line | AA |
| `primary` / `accent` `#984536` | `#F7EFE8` / `#EEDFD3` / glow / glass | 5.70 / 4.98 / 4.63 / 5.84 | links, hanzi, vocab | AA |
| `accent` `#984536` | `primaryContainer` `#F3D3C9` | 4.62 | hanzi on active line | AA |
| `onPrimary` `#FFFFFF` | `primary` `#984536` | 6.48 | filled buttons | AA |
| `onPrimaryContainer` `#5A1E14` | `#F3D3C9` | 9.18 | | AA |
| `error` `#B3261E` | `#EEDFD3` / glow / glass | 5.02 / 4.67 / 5.89 | | AA |
| `onError` `#FFFFFF` | `#B3261E` | 6.54 | | AA |
| `outline` `#8A736B` | `#EEDFD3` / glow | 3.40 / 3.16 | control boundary | ≥ 3:1 |
| `brand` `#C4695A` | `#EEDFD3` / `#FFFFFF` | 2.92 / 3.81 | **decorative only** | n/a |
| `primary` `#984536` | `errorContainer` `#F9DEDC` | 5.10 | (superseded below, review.md round 1 m1) | AA |
| `onErrorContainer` `#410E0B` | `errorContainer` `#F9DEDC` | 12.77 | "Try again" on the failure banner | AA |

**Dark**
| Foreground | Background | Ratio | Use | Pass |
|---|---|---|---|---|
| `onSurface` `#F2E6DF` | `#1F1715` / `#2A201D` / glow / glass | 14.40 / 12.97 / 13.11 / 13.58 | body text | AA |
| `onSurfaceVariant` `#C9B5AD` | `#1F1715` / `#2A201D` / glow | 8.98 / 8.09 / 8.17 | | AA |
| `onSurfaceVariant` | `primaryContainer` `#6E2E22` | 5.15 | pinyin on active line | AA |
| `primary` / `accent` `#E8A595` | `#1F1715` / `#2A201D` / glow | 8.60 / 7.75 / 7.83 | | AA |
| `accent` `#E8A595` | `primaryContainer` `#6E2E22` | 4.93 | hanzi on active line | AA |
| `onPrimary` `#5A1E14` | `primary` `#E8A595` | 6.28 | filled buttons | AA |
| `onPrimaryContainer` `#FFDAD3` | `#6E2E22` | 7.81 | | AA |
| `error` `#F2B8B5` | `#1F1715` / `#2A201D` | 10.32 / 9.30 | | AA |
| `onError` `#601410` | `#F2B8B5` | 7.66 | | AA |
| `outline` `#A08C85` | `#1F1715` / `#2A201D` | 5.53 / 4.98 | control boundary | ≥ 3:1 |
| `primary` `#E8A595` | `errorContainer` `#8C1D18` | 4.45 | fails AA for normal text (review.md round 1, m1) | fail |
| `onErrorContainer` `#F9DEDC` | `errorContainer` `#8C1D18` | 7.17 | "Try again" on the failure banner | AA |

Overlays on video (the double-tap indicator, item #4) must use white on a black scrim of at least 60% opacity. That gives 5.74:1 even over a white frame; 54% gives only 4.61:1.

The ratios were computed with the WCAG 2.1 relative-luminance formula. If a token or `GlassBackground.glowOpacity` changes, recompute them and update this table.

## Consequences
- No indigo seed remains in `core/`. The red `0xFFD32F2F`/`0xFFEF9A9A` in `features/lesson/presentation/widgets/lesson_colors.dart` stays until plan item #7 switches to `GlassTokens.accent` and deletes that file (AC1 grep).
- Pages must wrap their `Scaffold` in `GlassBackground` and set `backgroundColor: Colors.transparent`. A page that forgets this falls back to the opaque `scaffoldBackgroundColor` (`surface`), so it still looks right, just flat.
- Blur cost is bounded by convention and code review, not enforced by code. Plan item 12 checks it in profile mode.
- Users on "Reduce Transparency" but not "Increase Contrast" still get translucency (R4).
- `/clip` always auto-picks. Opening `/clip` or `/clip/lesson` directly (tests, a future deep link) builds an Import page that opens the picker. There are no external deep links yet. If one is added, pass `autoPick` through `extra` or a query parameter instead.
- `features/home` exists with entities and a skeleton page only. Its domain has no repository until TASK-006.

## Alternatives considered
- **`ColorScheme.fromSeed(#C4695A)`:** less code, but M3 tonal generation shifts the hues away from the reference and gives no control over the contrast pairs. Rejected.
- **Packages (`glassmorphism`, `liquid_glass_renderer`, `flutter_acrylic`):** forbidden by NFR8. Shader-based refraction is also out of scope.
- **Blur on every card:** the most faithful look, but it means about 80 non-lazy script lines each with a `BackdropFilter`, which is a known jank source. Rejected for `GlassCard` without blur.
- **`GlassBackground` once in `MaterialApp.builder`:** one place instead of each page, but every route would then need a transparent background, and pages overlap visibly during push transitions. Rejected for a per-page wrapper.
- **Nesting `/clip` under `/`:** a deep link to `/clip/lesson` would also build Home underneath. Rejected for now because there are no deep links and the plan's route contract keeps them as siblings. Revisit with deep links.
- **Keeping the spec's `#9E4A3A` / `#7A3426`:** both passed only under the large-text exception on the active line. Rejected for the slightly darker values in Decision 2.
