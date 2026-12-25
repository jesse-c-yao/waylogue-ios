# Waylogue iOS

This repository contains the native iOS implementation of Waylogue.

## Technical Direction

- Build the application using SwiftUI.
- Use the Mapbox Maps SDK for the interactive globe overview and journey
  overlays.
- Use MapKit for country-level maps, city highlights, and geographic context.
- Consume journey data from device-local persistence; Mapbox basemap tiles need
  a network connection unless the user has downloaded offline regions.

Detailed project structure, deployment targets, and implementation conventions
will be added as the iOS application is developed.

## Module boundaries

- `Waylogue/` contains the application shell, screens, and product-specific
  adaptation of app data.
- `Packages/WaylogueData/` contains the local Journey persistence model.
- `Packages/WaylogueGeography/` contains offline country lookup and bundled
  Natural Earth data for country-level maps and location selection. Earth view
  rendering is provided by the Mapbox Maps SDK.

Set `MAPBOX_PUBLIC_TOKEN` in `Config/Mapbox.local.xcconfig` to load the Mapbox
basemap. Copy `Config/Mapbox.local.xcconfig.example` as a starting point. Use a
public `pk.` token and keep it out of source control; the local config file is
ignored by Git.

The Earth screen uses the Mapbox Standard style in globe projection. The
country detail page also uses the Mapbox SDK, with local geography data layered
over the basemap for region boundaries and visit status. The geography package
also supports country hit-testing and location selection. The previous
RealityKit sphere, custom globe texture renderer, and procedural space backdrop
have been removed.

Mapbox offline packs can cover selected regions and zoom ranges. The globe's
full-detail world basemap is not bundled with the app.
