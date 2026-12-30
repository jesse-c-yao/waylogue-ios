# Waylogue iOS

SwiftUI travel atlas for recording journeys.

## Maps

The globe uses Mapbox Maps and country boundaries. It displays country names and
visited-country fills. Set `MAPBOX_PUBLIC_TOKEN` in the ignored
`Config/Mapbox.local.xcconfig` using the example file as a template.

Tapping a country or the home-country shortcut fits its outline on the globe.
The camera uses bundled country polygons and falls back to Mapbox country tiles
for small countries without an offline outline. Each city flag previews its latest visit. Tap the preview to open the city’s
Journey list, then select a visit for details. A blue home-city flag can also
show an empty state. The standalone country
map remains in the source for reuse.

The journey editor lets users select a city for any country with available
points or enter a city manually. Existing records are matched by city ID or
an unambiguous name. Unmatched entries are geocoded for display using Mapbox
Search when a token and network connection are available. Coordinates from
that lookup are kept in memory.

## Country atlas data

City points are derived from [GeoNames](https://www.geonames.org/), distributed
under the [CC BY license](https://www.geonames.org/export/). The generator
selects city-scale administrative seats and larger populated places from
`cities5000`. For China it selects capital, first-order and second-order
administrative seats. Classification varies by country and the result is not
an exhaustive register of cities. Some points may represent administrative
seats rather than legally defined cities.

Each city point is also tagged with its Natural Earth admin-1 province where a
matching region exists, so the profile can offer a country → province → city
picker. Countries without admin-1 coverage fall back to country → city.

Country and region outlines are derived from [Natural Earth](https://www.naturalearthdata.com/),
which provides [public-domain data](https://www.naturalearthdata.com/about/terms-of-use/).
The source scales are 1:110m for countries and 1:50m for regions. Coverage of
regions and small countries is incomplete. The map reports missing boundaries
or points. The initial view frames the main landmass and nearby islands.
These datasets do not constitute an official map approval.

To regenerate the bundled data, download GeoNames `cities5000.zip` from
[the GeoNames export](https://download.geonames.org/export/dump/) and Natural
Earth `ne_110m_admin_0_countries.geojson` and
`ne_50m_admin_1_states_provinces.geojson` from the
[Natural Earth vector repository](https://github.com/nvkelso/natural-earth-vector/tree/master/geojson).
Then run

```bash
python3 Tools/GlobalAtlas/generate.py --cities /path/to/cities5000.zip \
  --countries /path/to/ne_110m_admin_0_countries.geojson \
  --regions /path/to/ne_50m_admin_1_states_provinces.geojson
```

## Project

- `Waylogue/` contains the app and map views.
- `Packages/WaylogueData/` contains the journey model and local persistence.
- `project.yml` defines the Xcode project. Run `xcodegen generate` after adding
  source files or changing dependencies.

## Verification

```bash
swift test --package-path Packages/WaylogueData
xcodebuild -project Waylogue.xcodeproj -scheme Waylogue \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```
