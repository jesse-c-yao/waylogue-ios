# Waylogue iOS

This repository contains the native iOS implementation of Waylogue.

## Technical Direction

- Build the application using SwiftUI.
- Use RealityKit for the interactive 3D Earth overview and travel-experience
  highlights.
- Use MapKit for country-level maps, city highlights, and geographic context.
- Consume app data from the device-local persistence layer; the iOS client must
  not require user registration or a network connection for its core experience.

Detailed project structure, deployment targets, and implementation conventions
will be added as the iOS application is developed.

## Module boundaries

- `Waylogue/` contains the application shell, screens, and product-specific
  adaptation of app data.
- `Packages/WaylogueData/` contains the local Journey persistence model.
- `Packages/WaylogueGlobe/` is an independent local Swift package containing
  the interactive globe, country atlas, political renderer, and bundled
  boundary data. It has no dependency on the Waylogue application model.

The globe package is intentionally self-contained so it can later move into a
separate repository and be consumed as a remote Swift package.
