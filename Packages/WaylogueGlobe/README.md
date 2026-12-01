# WaylogueGlobe

An isolated iOS globe component for Waylogue.

The package owns:

- the RealityKit sphere and gesture handling;
- a procedural galaxy backdrop with nebula light and stars;
- the globe ocean palette and atmosphere glow;
- political country boundaries;
- country lookup by latitude and longitude;
- country fill states and label rendering;
- journey-style markers supplied by the host app;
- the bundled Natural Earth country, province, city, and urban-area data used
  for offline lookup and internal country maps.

The package has no dependency on the Waylogue app or its Journey model.
The host app maps its own model into `GlobeMarker` values.

## Public surface

- `WaylogueGlobeView`: interactive globe with country selection callback;
- `GlobeMarker`: latitude, longitude, label, and stable identifier;
- `GlobeCountry`: canonical country identity and localized names;
- `CountryAtlas`: offline coordinate and country-code lookup.

## Integration

The package is currently consumed as a local Swift package:

```swift
import WaylogueGlobe

WaylogueGlobeView(
    zoomPercent: $zoomPercent,
    languageCode: "en",
    homeCountryCode: "CHN",
    highlightedCountryCodes: visitedCodes,
    markers: markers
)
```

The directory is intentionally self-contained so it can become a dedicated
repository and remote Swift package without moving app code.

## Data

Country boundaries come from Natural Earth's
`ne_110m_admin_0_countries.geojson` dataset.
