# Phase 4 Implementation

The Earth view uses a flat political globe texture instead of placeholder land
markers.

- blue oceans;
- country polygons grouped into continent-related color families;
- simple country borders;
- English and Simplified Chinese country names with collision suppression;
- Taiwan rendered as part of China without a separate country label;
- no terrain, relief, contour, or other geographic texture;
- Journey markers and destination labels remain on the globe.

The app chooses the English or Chinese texture using the same device-language
setting that selects app copy.

The texture is generated from Natural Earth's public-domain 1:110m Admin 0
Countries dataset.

## Regenerate

```bash
cd Tools/PoliticalGlobe
swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png \
  ../../Waylogue/Resources/earth-political-en.png \
  en

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png \
  ../../Waylogue/Resources/earth-political-zh.png \
  zh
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
