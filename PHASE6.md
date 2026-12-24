# Phase 6 Implementation

This phase document records the previous custom globe implementation. The
Earth screen was later replaced by Mapbox Maps SDK; see `README.md` for the
current architecture. The country detail map and offline country lookup remain
in `Packages/WaylogueGeography`.

## Country selection

- The globe has a spherical collision shape for hit testing.
- The globe uses a custom UV sphere whose longitude and latitude mapping is
  shared by rendering and hit testing.
- A tap casts a ray into the globe and converts the local hit point into
  latitude and longitude.
- The existing offline country atlas resolves the coordinate to a
  `GlobeCountry`.
- Country selection is exposed through `WaylogueGlobeView`'s
  `onCountrySelect` closure.
- Tap recognition waits for the pan gesture to fail, preserving free rotation.
- Country taps provide haptic plus scale feedback before navigation.
- Globe dragging decelerates with rotational inertia.

## Country map

- Selecting a country pushes a country map onto the existing navigation stack.
- The page uses the app's own SwiftUI Canvas vector renderer.
- No system or third-party basemap is displayed.
- The map opens at a calibrated 150 percent city-scale view.
- Zoom range is 50 to 200 percent.
- Below 100 percent the page switches to Natural Earth Admin-1 province and
  region geometry; at 100 percent and above it shows populated places.
- Country, province, and city datasets are bundled locally for offline
  rendering.
- Only that country's journeys are shown as map markers.
- Journey cards in the bottom panel link to the existing journey detail page.

## Map status colors

- Visited provinces are derived from Journey coordinates and rendered bright.
- Unvisited provinces use a dim version of the same regional palettes.
- Visited cities are derived from the nearest populated place to a Journey.
- Home city uses a unique gold treatment; the current default is Shanghai.
- Urban-area outlines are bundled to add visible city boundaries.
- A compact legend explains home, visited, and unvisited states.
