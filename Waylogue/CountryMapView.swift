import MapboxMaps
import SwiftUI
import WaylogueData
import WaylogueGeography

struct CountryMapView: View {
    @EnvironmentObject private var model: AppModel
    @State private var mapData: CountryMapData?

    let country: AtlasCountry

    private let languageCode = AppCopyProvider.currentLanguageCode

    private var countryName: String {
        country.displayName(languageCode: languageCode)
    }

    private var journeys: [Journey] {
        model.journeys.filter { $0.countryCode == country.id }
    }

    private var journeyMarkers: [JourneyMarker] {
        journeys.compactMap { journey in
            guard let latitude = journey.latitude,
                  let longitude = journey.longitude else {
                return nil
            }

            return JourneyMarker(
                id: journey.id.uuidString,
                latitude: latitude,
                longitude: longitude,
                label: journey.title
            )
        }
    }

    var body: some View {
        Group {
            if let mapData {
                CountryVectorMap(
                    data: mapData,
                    journeyMarkers: journeyMarkers,
                    visitedRegionIDs: visitedRegionIDs(in: mapData),
                    visitedCityIDs: visitedCityIDs(in: mapData),
                    homeCityID: homeCityID(in: mapData),
                    languageCode: languageCode
                )
            } else {
                ProgressView()
                    .tint(AppTheme.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .task(id: country.id) {
            let countryCode = country.id
            mapData = await Task.detached(priority: .userInitiated) {
                CountryAtlas.mapData(for: countryCode)
            }.value
        }
        .safeAreaInset(edge: .bottom) {
            countrySummary
        }
        .navigationTitle(countryName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var countrySummary: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(countryName)
                        .font(.headline)
                        .foregroundStyle(AppTheme.primaryText)

                    Text(countryStatus)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }

                Spacer()

                Text(localized("Pinch out for regions", "双指缩小查看地区"))
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            if journeys.isEmpty {
                Text(localized("No journeys here yet.", "这里还没有旅程。"))
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(journeys) { journey in
                            NavigationLink {
                                JourneyDetailView(journeyID: journey.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(journey.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text(journey.destination)
                                        .font(.caption2)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(AppTheme.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(AppTheme.background.opacity(0.8))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private func visitedRegionIDs(
        in mapData: CountryMapData
    ) -> Set<String> {
        Set(journeyCoordinates.compactMap { coordinate in
            mapData.region(containing: coordinate)?.id
        })
    }

    private func visitedCityIDs(
        in mapData: CountryMapData
    ) -> Set<String> {
        Set(journeyCoordinates.compactMap { coordinate in
            mapData.nearestCity(
                to: coordinate,
                maximumDistance: 0.5
            )?.id
        })
    }

    private func homeCityID(in mapData: CountryMapData) -> String? {
        guard country.id == "CHN" else {
            return nil
        }

        return mapData.cities.first {
            $0.nameEN == "Shanghai" || $0.nameZH == "上海"
        }?.id
    }

    private var journeyCoordinates: [GeoCoordinate] {
        journeys.compactMap { journey in
            guard let latitude = journey.latitude,
                  let longitude = journey.longitude else {
                return nil
            }

            return GeoCoordinate(
                latitude: latitude,
                longitude: longitude
            )
        }
    }

    private var countryStatus: String {
        if country.id == "CHN" {
            return localized("Home country", "家乡")
        }

        if journeys.isEmpty {
            return localized("Not visited", "尚未到访")
        }

        return localized(
            "\(journeys.count) journeys",
            "\(journeys.count) 段旅程"
        )
    }

    private func localized(_ english: String, _ chinese: String) -> String {
        languageCode == "zh" ? chinese : english
    }
}

private struct CountryVectorMap: View {
    let data: CountryMapData
    let journeyMarkers: [JourneyMarker]
    let visitedRegionIDs: Set<String>
    let visitedCityIDs: Set<String>
    let homeCityID: String?
    let languageCode: String

    @State private var zoomPercent = 150.0
    @State private var viewport: Viewport = .camera(
        center: CLLocationCoordinate2D(latitude: 30, longitude: 105),
        zoom: 3.5
    )

    private var isRegionMode: Bool { zoomPercent < 100 }

    private var initialZoom: Double {
        let points = data.countryPolygons.flatMap { $0.rings.flatMap { $0 } }
        guard let minLongitude = points.map(\.longitude).min(),
              let maxLongitude = points.map(\.longitude).max(),
              let minLatitude = points.map(\.latitude).min(),
              let maxLatitude = points.map(\.latitude).max() else {
            return 3.5
        }
        let span = max(maxLongitude - minLongitude, maxLatitude - minLatitude, 1)
        return min(max(log2(360 / span) + 0.25, 1.5), 7.5)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Map(viewport: $viewport) {
                GeoJSONSource(id: "country-detail-outline")
                    .data(.string(geoJSON(for: data.countryPolygons)))

                LineLayer(id: "country-detail-border", source: "country-detail-outline")
                    .lineColor(StyleColor(red: 120, green: 218, blue: 231, alpha: 1)!)
                    .lineWidth(2.0)
                    .lineOpacity(0.92)
                    .slot(.top)

                GeoJSONSource(id: "country-detail-regions-visited")
                    .data(.string(geoJSON(for: data.regions.filter { visitedRegionIDs.contains($0.id) }.flatMap(\.polygons))))

                FillLayer(id: "country-detail-regions-visited-fill", source: "country-detail-regions-visited")
                    .fillColor(StyleColor(red: 49, green: 190, blue: 158, alpha: 1)!)
                    .fillOpacity(0.58)
                    .slot(.middle)

                LineLayer(id: "country-detail-regions-visited-line", source: "country-detail-regions-visited")
                    .lineColor(StyleColor(red: 124, green: 255, blue: 218, alpha: 1)!)
                    .lineWidth(1.2)
                    .slot(.middle)

                GeoJSONSource(id: "country-detail-regions-unvisited")
                    .data(.string(geoJSON(for: data.regions.filter { !visitedRegionIDs.contains($0.id) }.flatMap(\.polygons))))

                FillLayer(id: "country-detail-regions-unvisited-fill", source: "country-detail-regions-unvisited")
                    .fillColor(StyleColor(red: 60, green: 116, blue: 139, alpha: 1)!)
                    .fillOpacity(0.20)
                    .slot(.middle)

                LineLayer(id: "country-detail-regions-unvisited-line", source: "country-detail-regions-unvisited")
                    .lineColor(StyleColor(red: 198, green: 228, blue: 230, alpha: 1)!)
                    .lineWidth(0.7)
                    .lineOpacity(0.64)
                    .slot(.middle)

                ForEvery(data.regions) { region in
                    MapViewAnnotation(coordinate: CLLocationCoordinate2D(
                        latitude: region.center.latitude,
                        longitude: region.center.longitude
                    )) {
                        Text(languageCode == "zh" ? region.nameZH : region.nameEN)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(visitedRegionIDs.contains(region.id) ? .white : .white.opacity(0.72))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 4))
                    }
                    .allowOverlap(false)
                    .minZoom(0)
                    .maxZoom(initialZoom)
                }

                ForEvery(data.cities.filter { $0.rank <= 10 }.sorted { $0.rank < $1.rank }) { city in
                    let isHome = city.id == homeCityID
                    let isVisited = visitedCityIDs.contains(city.id)
                    MapViewAnnotation(coordinate: CLLocationCoordinate2D(
                        latitude: city.coordinate.latitude,
                        longitude: city.coordinate.longitude
                    )) {
                        VStack(spacing: 3) {
                            Circle()
                                .fill(isHome ? Color.orange : (isVisited ? Color.mint : Color.white.opacity(0.78)))
                                .frame(width: isHome ? 9 : 7, height: isHome ? 9 : 7)
                                .overlay(Circle().stroke(.black.opacity(0.55), lineWidth: 1))
                            Text(languageCode == "zh" ? city.nameZH : city.nameEN)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(isHome ? .orange : (isVisited ? .mint : .white.opacity(0.82)))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                    .allowOverlap(false)
                    .minZoom(initialZoom)
                }

                ForEvery(journeyMarkers) { marker in
                    MapViewAnnotation(coordinate: CLLocationCoordinate2D(
                        latitude: marker.latitude,
                        longitude: marker.longitude
                    )) {
                        HStack(spacing: 5) {
                            Image(systemName: "flag.fill")
                                .font(.system(size: 9, weight: .bold))
                            Text(marker.label)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(Color(red: 1, green: 0.88, blue: 0.58))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.72), in: Capsule())
                        .overlay(Capsule().stroke(.orange.opacity(0.85), lineWidth: 1))
                    }
                    .allowOverlap(true)
                }
            }
            .mapStyle(.standard)
            .onAppear { setViewport() }
            .id(data.country.id)

            VStack(spacing: 8) {
                modeBadge
                    .allowsHitTesting(false)
                zoomControl
                statusLegend
                    .allowsHitTesting(false)
            }
            .padding(.top, 14)
        }
        .accessibilityLabel(localized("Interactive country map", "可交互国家地图"))
    }

    private var modeBadge: some View {
        Label(
            isRegionMode ? localized("Provinces / regions", "省份 / 地区") : localized("Cities", "城市"),
            systemImage: isRegionMode ? "map" : "building.2"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(AppTheme.primaryText)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var zoomControl: some View {
        HStack(spacing: 10) {
            Text(localized("Zoom", "缩放"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.secondaryText)
            Slider(value: $zoomPercent, in: 50...200, step: 5) { editing in
                if !editing { setViewport() }
            }
            .tint(AppTheme.accent)
            .accessibilityLabel(localized("Map zoom", "地图缩放"))
            .accessibilityValue("\(Int(zoomPercent))%")
            Text("\(Int(zoomPercent))%")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(AppTheme.primaryText)
                .frame(width: 42, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal, 14)
    }

    private var statusLegend: some View {
        HStack(spacing: 12) {
            legendItem(color: .orange, text: localized("Home city", "家乡城市"))
            legendItem(color: .mint, text: localized("Visited", "去过"))
            legendItem(color: .white.opacity(0.72), text: localized("Not visited", "未去过"))
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(AppTheme.secondaryText)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text)
        }
    }

    private func setViewport() {
        let zoomOffset = log2(zoomPercent / 100)
        viewport = .camera(
            center: CLLocationCoordinate2D(
                latitude: data.country.centerLatitude,
                longitude: data.country.centerLongitude
            ),
            zoom: min(max(initialZoom + zoomOffset, 1), 16),
            bearing: 0,
            pitch: 0
        )
    }

    private func geoJSON(for polygons: [GeoPolygon]) -> String {
        let features: [[String: Any]] = polygons.compactMap { polygon in
            let rings = polygon.rings.map { ring in
                ring.map { [$0.longitude, $0.latitude] }
            }
            guard !rings.isEmpty else { return nil }
            return [
                "type": "Feature",
                "properties": [:],
                "geometry": ["type": "Polygon", "coordinates": rings]
            ]
        }
        let collection: [String: Any] = ["type": "FeatureCollection", "features": features]
        guard let encoded = try? JSONSerialization.data(withJSONObject: collection),
              let string = String(data: encoded, encoding: .utf8) else {
            return "{\"type\":\"FeatureCollection\",\"features\":[]}"
        }
        return string
    }

    private func localized(_ english: String, _ chinese: String) -> String {
        languageCode == "zh" ? chinese : english
    }
}
