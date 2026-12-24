# Phase 4 Implementation

Historical phase record. The custom political globe renderer described here
was later removed and replaced by Mapbox Maps SDK; see `README.md` for the
current architecture.

The Earth view uses a flat political globe texture instead of placeholder land
markers.

- blue oceans;
- country polygons grouped into continent-related color families;
- simple country borders;
- English and Simplified Chinese country labels;
- Taiwan rendered as part of China without a separate country label;
- no terrain, relief, contour, or other geographic texture;
- Journey markers and destination labels remain on the globe.

## Zoom and label detail

- Zoom range: 50%–200%;
- default zoom: 100%;
- one-finger drag: free globe rotation;
- two-finger pinch: zoom;
- top slider: precise zoom control.

Country labels change with zoom:

- 50%–74%: no country names;
- 75%–149%: major country names;
- 150%–200%: detailed country names, including smaller countries.

The app chooses the English or Chinese texture using the same device-language
setting that selects app copy.

## Regenerate

```bash
cd Tools/PoliticalGlobe

swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-en-major.png \
  en 3

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-en-detail.png \
  en 6

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-zh-major.png \
  zh 3

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-zh-detail.png \
  zh 6
```
