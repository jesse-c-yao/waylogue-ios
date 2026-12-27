# WaylogueData

This package contains Waylogue's current local data model and persistence layer.

## Offline Model

- No registration or login is required.
- Core data functionality does not depend on the internet.
- Journey data stays on the device. Existing embedded covers are preserved.
- No remote account or cloud service is required.

## Device Migration

The package exports and imports the current `AtlasArchive` JSON format so an
Atlas can be moved between phones through local file transfer.

The archive preserves:

- stable journey UUIDs, creation times and custom titles
- country and city IDs, destinations, companions, notes and articles
- optional Gregorian days stored as YYYY-MM-DD
- legacy cover bytes and separate photo and video reference lists

Version 2 reads version 1 archives and old local arrays. Legacy timestamps are
interpreted in the device’s time zone at migration because the original time
zone was never recorded. Existing titles remain manual until explicitly reset.
The local profile is separate from the archive. Media references do not
transfer media or grant access to a Photos library.
