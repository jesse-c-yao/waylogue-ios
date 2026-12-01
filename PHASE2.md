# Phase 2 Implementation

Phase 2 completes local Journey management:

- Journey list navigation
- Journey detail screen
- Edit existing journeys
- Delete journeys with confirmation
- Cover-photo selection using PhotosPicker
- Local photo compression before persistence
- Store-level update and delete operations
- Regression tests for update and delete

All data remains on-device. No registration, network service, or remote account
is required.

## Verification

```bash
swift test \
  --package-path Packages/WaylogueData

xcodebuild \
  -project Waylogue.xcodeproj \
  -scheme Waylogue \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## Deferred

- location selection and map markers
- multiple photos per journey
- rich text article editing
- export/import UI for device migration
- reusable component and theme packages
