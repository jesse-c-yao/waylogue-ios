# Phase 3 Implementation

Phase 3 adds offline location and device-migration capabilities:

- optional latitude and longitude on local Journey records
- backward-compatible decoding for journeys created before coordinates existed
- MapKit location picker for selecting journey coordinates
- MapKit journey markers
- RealityKit globe markers for journeys with coordinates
- map preview in Journey detail
- local atlas export through the system file exporter
- local atlas import through the system file importer
- no backend, account, or cloud requirement

The exported archive is the existing versioned `AtlasArchive` JSON format and
can be moved through Files, AirDrop, or another local transfer mechanism.

## Verification

```bash
swift test --package-path Packages/WaylogueData

xcodebuild \
  -project Waylogue.xcodeproj \
  -scheme Waylogue \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## Deferred

- multiple photos per journey
- rich article blocks
- a fully curated offline map asset
- reusable component and theme packages
