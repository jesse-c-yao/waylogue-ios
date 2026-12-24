# Phase 1 Implementation

Historical phase record. The custom RealityKit globe described here was later
removed and replaced by Mapbox Maps SDK; see `README.md` for the current
architecture.

The initial iOS vertical slice includes:

- SwiftUI application shell
- splash-to-home transition
- Home navigation between Earth and Journey modes
- interactive RealityKit globe prototype
- MapKit world overview
- local journey list with empty state
- create-journey sheet
- localized English and Simplified Chinese app copy
- local `WaylogueData` package integration

## Build

```bash
xcodegen generate
xcodebuild \
  -project Waylogue.xcodeproj \
  -scheme Waylogue \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## Deferred

- journey detail and editing
- photographs and rich notes
- journey map coordinates and marker placement
- export/import UI for device migration
- reusable Aura component and theme packages
- production visual design and app icon
