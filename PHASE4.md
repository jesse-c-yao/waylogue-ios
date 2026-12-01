# Phase 4 Implementation

The Earth view now uses a flat political globe texture instead of placeholder
land markers.

- blue oceans;
- country polygons grouped into continent-related color families;
- simple country borders;
- English country names with collision suppression;
- Taiwan is rendered as part of China and does not receive a separate country label;
- no terrain, relief, contour, or other geographic texture;
- Journey markers and destination labels remain on the globe.

The texture is generated from Natural Earth's public-domain 1:110m Admin 0
Countries dataset.

## Regenerate

```bash
cd Tools/PoliticalGlobe
swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political.png
```

## Verification

```bash
xcodebuild \
  -project Waylogue.xcodeproj \
  -scheme Waylogue \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```
