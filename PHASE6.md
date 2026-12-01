# Phase 6 Implementation

## Country selection

- The globe has a spherical collision shape for hit testing.
- A tap casts a ray into the globe and converts the local hit point into
  latitude and longitude.
- The existing offline country atlas resolves the coordinate to a
  `GlobeCountry`.
- Country selection is exposed through `WaylogueGlobeView`'s
  `onCountrySelect` closure.
- Tap recognition waits for the pan gesture to fail, preserving free rotation.

## Country map

- Selecting a country pushes a country map onto the existing navigation stack.
- The map opens around the country's Natural Earth label point at a city-scale
  viewport.
- Zooming out past a latitude span of 7 degrees switches to region mode, using
  MapKit's administrative labels and boundaries with a flatter map treatment.
- Only that country's journeys are shown as map markers.
- Journey cards in the bottom panel link to the existing journey detail page.
