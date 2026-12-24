# WaylogueGeography

Offline geographic data helpers used by the Waylogue app.

The package provides:

- country lookup by latitude and longitude;
- country boundaries for Mapbox journey-state overlays;
- province, populated-place, and urban-area data for the internal country map;
- Natural Earth GeoJSON resources bundled for offline use.

The package does not render the Earth view. The app uses Mapbox Maps SDK for
that screen.

Country boundaries come from Natural Earth's
`ne_110m_admin_0_countries.geojson` dataset. The province, city, and urban-area
datasets are also bundled locally.
