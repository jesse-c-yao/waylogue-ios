# Waylogue Backend

This repository contains the data and service layer for Waylogue.

## MVP Mode: Offline

Waylogue is initially defined as an offline-first application:

- No user registration or login is required.
- Core app functionality does not depend on internet access.
- User data is stored locally on the user's phone using the device's database
  and storage capabilities.
- No remote account or cloud service is required for the initial product.

## Future Requirement: Device Migration

The data model and persistence layer must be designed so that user data can
eventually be migrated from one phone to another.

The migration mechanism is not implemented yet. Future design work should
consider:

- a portable export format;
- reliable import and validation;
- preservation of photographs, notes, journey metadata, and relationships;
- secure transfer and backup;
- versioned data migration across app releases.

The initial implementation should avoid choices that make portable export
impossible.
