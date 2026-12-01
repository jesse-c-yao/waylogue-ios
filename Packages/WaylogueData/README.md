# WaylogueData

This package contains Waylogue's current local data model and persistence layer.

## Offline Model

- No registration or login is required.
- Core data functionality does not depend on the internet.
- Journey data and photographs are stored locally on the user's phone.
- No remote account or cloud service is required.

## Device Migration

The package exports and imports the current `AtlasArchive` JSON format so an
Atlas can be moved between phones through local file transfer.

The archive preserves:

- journey metadata;
- notes and companion information;
- cover photographs;
- map coordinates.
