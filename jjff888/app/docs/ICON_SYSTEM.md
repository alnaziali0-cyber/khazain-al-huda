# Khazaen Al-Huda — Icon System

## Source
The application uses the `material_symbols_icons` Flutter package, which provides Google's official Material Symbols font glyphs. The project uses the rounded family for a coherent, readable interface. These are vector font icons rendered by Flutter, not AI-generated raster illustrations.

Package: `material_symbols_icons: ^4.2960.0`
License: Apache-2.0
Package documentation: https://pub.dev/packages/material_symbols_icons

The package page documents 4,264 icons in the included Material Symbols release and supports outlined, rounded and sharp variants.

## Single registry
All app-level icon choices belong in `lib/core/icons/app_icons.dart`. Feature screens should use `AppIcons.*` instead of selecting unrelated icons ad hoc.

## Main mapping
| Purpose | Registry key |
|---|---|
| Home | `AppIcons.home` |
| Quran | `AppIcons.quran` |
| Sections | `AppIcons.sections` |
| Favorites | `AppIcons.favorites` |
| Settings | `AppIcons.settings` |
| Duas | `AppIcons.duas` |
| Ziyarat | `AppIcons.ziyarat` |
| Library | `AppIcons.library` |
| Audio | `AppIcons.audio` |
| Prayer times | `AppIcons.prayer` |
| Qibla | `AppIcons.qibla` |
| Calendar | `AppIcons.calendar` |
| Search | `AppIcons.search` |
| Support | `AppIcons.support` |
| Notifications | `AppIcons.notifications` |
| Tasbih / tap action | `AppIcons.touch` |
| Add / reset | `AppIcons.add`, `AppIcons.refresh` |

## Adding an icon
1. Find the official Material Symbols name.
2. Add a semantic constant to `AppIcons`.
3. Use that constant in the feature component.
4. Keep icon sizes, stroke weight and color treatment consistent with the existing design system.


## Launcher assets
The original logo is preserved in `assets/brand/source_logo.jpg`; a transparent trimmed PNG is used in the UI. A 1024×1024 opaque app icon and a transparent adaptive foreground are included under `assets/launcher/`. Launcher generation is configured through `flutter_launcher_icons` in `pubspec.yaml` for Android, iOS, Web, Windows and macOS. The 1024px PNG is also provided for later Linux runner packaging.
