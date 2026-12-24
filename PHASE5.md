# Phase 5 Implementation

Historical phase record. The custom political globe renderer described here
was later removed and replaced by Mapbox Maps SDK; see `README.md` for the
current architecture.

The Earth view now communicates travel status through three country fills:

- home country, China: saturated gold;
- visited other countries: a coherent bright teal with subtle variation;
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
- A procedural deep-space backdrop adds nebula light and a deterministic starfield.
- The political ocean uses a brighter blue so the globe separates from the background.
- Country labels use a restrained map-ink treatment with no outline or plate.
- English labels use uppercase tracking; Chinese labels retain their normal form.
- Light labels receive a subtle shadow; dark labels remain clean on lighter fills.
- Major labels fade in from 70 to 80 percent.
- Detailed labels fade in from 140 to 155 percent.
- Country borders use a stable, slightly heavier texture stroke.

## Platform

Dynamic `CGImage` texture creation requires iOS 18, so the minimum deployment
target is now iOS 18.
