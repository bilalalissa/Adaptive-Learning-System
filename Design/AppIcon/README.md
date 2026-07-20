# Memory Mosaic brand assets

Phase 04 introduces the original Memory Mosaic identity selected by the developer after comparing seven distinct visual directions. Five asymmetric learning tiles surround a deliberate central opening; the lifted saffron tile represents recall and the open center represents room for new understanding. The mark is text-free and uses large shapes so it remains recognizable on the Home Screen, in Spotlight and Settings, and in compact macOS contexts.

## Production source

The reproducible SVG masters in `Sources/` are the production source of truth:

- `MemoryMosaic-Light.svg`: opaque cream field with forest, jade, mint, and saffron tiles.
- `MemoryMosaic-Dark.svg`: transparent appearance with light mint, jade, and saffron tiles.
- `MemoryMosaic-Tinted.svg`: transparent grayscale foreground for system tinting.
- `MemoryMosaic-Lock.svg`: circular lock/onboarding badge with a cream padlock and five miniature mosaic tiles.

The sources are square and intentionally have no pre-rounded corners. Apple applies the platform mask. The iPadOS catalog in the app contains 1024-pixel Light, Dark, and Tinted inputs. `macOS/Assets.xcassets` contains complete 16–1024-pixel default, dark-review, and tinted-review AppIcon sets for a future macOS target.

Palette: deep forest `#0B2B26`, forest `#17483C`, jade `#2F8F72`, mint `#73D6B0`, saffron `#F2A900`, and cream `#F5F1E8`. Dark and tinted sources use appearance-specific equivalents recorded directly in their SVG files.

## Generated exploration provenance

`Concepts/Alternatives/Memory-Mosaic.png` is the selected design exploration, not the production master. It was created on 2026-07-19 with OpenAI's built-in image generation tool in generate mode. No external image or logo was supplied.

Generation prompt:

> Create a compact asymmetric arrangement of five rounded knowledge tiles organized around one lifted saffron recall tile; show a square app icon, standalone mosaic, tile-derived lock badge, modular pattern, and palette swatches using forest, jade, mint, saffron, and cream. Keep the geometry flat, vector-friendly, minimal, and legible around 24–32 pixels. Use no text, letters, numbers, brain, book, graduation cap, face, eye, Apple logo, existing logo, device mockup, or watermark.

The selected generated board informed composition and palette only. The production masters were redrawn as simple deterministic SVG geometry so every shipped raster can be regenerated and audited. Small-size checks at 64 and 32 pixels preserve the central opening and five-tile silhouette.

The six unselected directions and the original Adaptive Path candidate remain review-only provenance under `Concepts/`. They are not part of the app target. Memory Mosaic completed its fresh real-iPad appearance review and was approved for Phase 04 publication by the developer.

## System icons

In-app semantic actions use Apple SF Symbols by system name through SwiftUI; symbol artwork is not copied into this repository. `SemanticIcon` owns the stable Today, Session, Library, Progress, Settings, Lock, Handwriting, Import, and Export mappings and their localized accessibility labels.
