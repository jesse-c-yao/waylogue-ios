# Phase 5 Implementation

The Earth view now communicates travel status through three country fills:

- home country, China: saturated gold;
- visited other countries: bright continent-family colors;
- unvisited other countries: low-saturation gray.

China is a distinct home-country category, so its fill remains gold in both
visited and unvisited states. Taiwan is part of China and has no separate
country label.

## Country data

- Political boundaries come from the bundled Natural Earth GeoJSON file.
- Country lookup runs offline against the polygon boundaries.
- A Journey stores the selected location country code.
- The political texture is rebuilt only when the language, zoom label tier, or
  visited-country set changes.

## Rendering and contrast

- The political texture uses an unlit material so gray countries remain gray
  rather than being washed out by scene lighting.
- Label color follows the WCAG relative-luminance contrast calculation for its
  country fill.
- Labels use an opposite-tone halo so names remain legible across borders and
  nearby map regions.
- Country labels still follow the existing zoom tiers.

## Platform

Dynamic `CGImage` texture creation requires iOS 18, so the minimum deployment
target is now iOS 18.
