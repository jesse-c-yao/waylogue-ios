# Phase 1 Implementation

The initial data layer includes:

- `Journey` model
- atomic local JSON persistence
- local `OfflineJourneyStore` actor
- journey add/load operations
- portable `AtlasArchive` export and import APIs
- archive format versioning
- round-trip tests for storage and device migration

## Test

```bash
swift test
```

The package currently uses a local JSON file in Application Support as the
initial persistence implementation. The storage backend remains behind the
`OfflineJourneyStore` API so it can later move to a database without changing
the iOS feature code.
