# Phase 6 Implementation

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

## Country map

- Selecting a country pushes a country map onto the existing navigation stack.
- The page uses the app's own SwiftUI Canvas vector renderer.
- No system or third-party basemap is displayed.
- The map opens at city scale around the selected country.
- Zooming out switches from populated-place labels to Natural Earth Admin-1
  province and region geometry.
- Country, province, and city datasets are bundled locally for offline
  rendering.
- Only that country's journeys are shown as map markers.
- Journey cards in the bottom panel link to the existing journey detail page.
