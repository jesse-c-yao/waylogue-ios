import SwiftUI
import WaylogueData
import WaylogueGlobe

struct CountryMapView: View {
    @EnvironmentObject private var model: AppModel
    @State private var mapData: CountryMapData?

    let country: GlobeCountry

    private let languageCode = AppCopyProvider.currentLanguageCode

    private var countryName: String {
        country.displayName(languageCode: languageCode)
    }

    private var journeys: [Journey] {
        model.journeys.filter { $0.countryCode == country.id }
    }

    private var journeyMarkers: [GlobeMarker] {
        journeys.compactMap { journey in
            guard let latitude = journey.latitude,
                  let longitude = journey.longitude else {
                return nil
            }

            return GlobeMarker(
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
    let journeyMarkers: [GlobeMarker]
    let languageCode: String

    @State private var zoomPercent = 150.0
    @State private var offset = CGSize.zero
    @GestureState private var dragTranslation = CGSize.zero
    @GestureState private var pinchScale = 1.0

    private let minimumPercent = 50.0
    private let maximumPercent = 200.0
    private let regionThresholdPercent = 100.0
    private let projectionScaleAt150Percent = 4.0

    private var effectivePercent: Double {
        min(
            max(zoomPercent * pinchScale, minimumPercent),
            maximumPercent
        )
    }

    private var projectionZoom: Double {
        effectivePercent / 150.0 * projectionScaleAt150Percent
    }

    private var isRegionMode: Bool {
        effectivePercent < regionThresholdPercent
    }

    var body: some View {
        GeometryReader { proxy in
            let projection = MapProjection(
                data: data,
                viewport: proxy.size,
                zoom: projectionZoom,
                offset: CGSize(
                    width: offset.width + dragTranslation.width,
                    height: offset.height + dragTranslation.height
                )
            )

            ZStack(alignment: .top) {
                Canvas { context, size in
                    draw(
                        context: &context,
                        size: size,
                        projection: projection
                    )
                }
                .contentShape(Rectangle())
                .gesture(dragGesture)
                .simultaneousGesture(pinchGesture)

                VStack(spacing: 8) {
                    modeBadge
                        .allowsHitTesting(false)

                    zoomControl
                }
                .padding(.top, 14)
            }
        }
        .accessibilityLabel(
            localized("Interactive country map", "可交互国家地图")
        )
    }

    private var modeBadge: some View {
        Label(
            isRegionMode
                ? localized("Provinces / regions", "省份 / 地区")
                : localized("Cities", "城市"),
            systemImage: isRegionMode ? "map" : "building.2"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(AppTheme.primaryText)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }

    private var zoomControl: some View {
        HStack(spacing: 10) {
            Text(localized("Zoom", "缩放"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.secondaryText)

            Slider(
                value: $zoomPercent,
                in: minimumPercent...maximumPercent,
                step: 5
            )
            .tint(AppTheme.accent)
            .accessibilityLabel(localized("Map zoom", "地图缩放"))
            .accessibilityValue("\(Int(effectivePercent))%")

            Text("\(Int(effectivePercent))%")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(AppTheme.primaryText)
                .frame(width: 42, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .padding(.horizontal, 14)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($dragTranslation) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                offset.width += value.translation.width
                offset.height += value.translation.height
            }
    }

    private var pinchGesture: some Gesture {
        MagnificationGesture()
            .updating($pinchScale) { value, state, _ in
                state = value
            }
            .onEnded { value in
                zoomPercent = min(
                    max(zoomPercent * value, minimumPercent),
                    maximumPercent
                )
            }
    }

    private func draw(
        context: inout GraphicsContext,
        size: CGSize,
        projection: MapProjection
    ) {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.02, green: 0.06, blue: 0.11),
                    Color(red: 0.015, green: 0.10, blue: 0.14)
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: size.height)
            )
        )

        for polygon in data.countryPolygons {
            let path = projectedPath(
                for: polygon,
                projection: projection
            )
            context.fill(
                path,
                with: .color(
                    Color(red: 0.10, green: 0.42, blue: 0.56)
                        .opacity(0.82)
                ),
                style: FillStyle(eoFill: true)
            )
            context.stroke(
                path,
                with: .color(
                    Color(red: 0.62, green: 0.92, blue: 0.92)
                        .opacity(0.72)
                ),
                lineWidth: 1.15
            )
        }

        for (index, region) in data.regions.enumerated() {
            for polygon in region.polygons {
                let path = projectedPath(
                    for: polygon,
                    projection: projection
                )
                context.fill(
                    path,
                    with: .color(regionColor(index: index)),
                    style: FillStyle(eoFill: true)
                )
                context.stroke(
                    path,
                    with: .color(
                        Color.white.opacity(isRegionMode ? 0.34 : 0.16)
                    ),
                    lineWidth: isRegionMode ? 0.9 : 0.55
                )
            }
        }

        var occupied: [CGRect] = []

        if isRegionMode {
            for region in data.regions {
                let name = languageCode == "zh"
                    ? region.nameZH
                    : region.nameEN.uppercased()
                let point = projection.point(for: region.center)

                guard projection.contains(point, padding: 30) else {
                    continue
                }

                drawLabel(
                    name,
                    at: point,
                    color: AppTheme.primaryText.opacity(0.92),
                    context: &context,
                    occupied: &occupied
                )
            }
        } else {
            let visibleCities = data.cities
                .filter { $0.rank <= 10 }
                .sorted { $0.rank < $1.rank }

            for city in visibleCities {
                let point = projection.point(for: city.coordinate)

                guard projection.contains(point, padding: 24) else {
                    continue
                }

                let dot = CGRect(
                    x: point.x - 2.2,
                    y: point.y - 2.2,
                    width: 4.4,
                    height: 4.4
                )
                context.fill(
                    Path(ellipseIn: dot),
                    with: .color(AppTheme.accent)
                )

                let name = languageCode == "zh"
                    ? city.nameZH
                    : city.nameEN.uppercased()
                drawLabel(
                    name,
                    at: CGPoint(x: point.x, y: point.y - 12),
                    color: AppTheme.primaryText.opacity(0.88),
                    context: &context,
                    occupied: &occupied
                )
            }
        }

        for marker in journeyMarkers {
            let point = projection.point(
                for: GlobeCoordinate(
                    latitude: marker.latitude,
                    longitude: marker.longitude
                )
            )

            guard projection.contains(point, padding: 30) else {
                continue
            }

            let halo = CGRect(
                x: point.x - 8,
                y: point.y - 8,
                width: 16,
                height: 16
            )
            context.fill(
                Path(ellipseIn: halo),
                with: .color(
                    Color(red: 0.98, green: 0.72, blue: 0.30)
                        .opacity(0.20)
                )
            )
            context.fill(
                Path(
                    ellipseIn: halo.insetBy(dx: 4, dy: 4)
                ),
                with: .color(
                    Color(red: 0.98, green: 0.72, blue: 0.30)
                )
            )
            drawLabel(
                marker.label,
                at: CGPoint(x: point.x, y: point.y + 16),
                color: Color(red: 1.0, green: 0.87, blue: 0.58),
                context: &context,
                occupied: &occupied
            )
        }
    }

    private func projectedPath(
        for polygon: GlobePolygon,
        projection: MapProjection
    ) -> Path {
        var path = Path()

        for ring in polygon.rings {
            guard let first = ring.first else {
                continue
            }

            path.move(to: projection.point(for: first))

            for coordinate in ring.dropFirst() {
                path.addLine(to: projection.point(for: coordinate))
            }
            path.closeSubpath()
        }

        return path
    }

    private func drawLabel(
        _ text: String,
        at point: CGPoint,
        color: Color,
        context: inout GraphicsContext,
        occupied: inout [CGRect]
    ) {
        let resolved = context.resolve(
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(color)
        )
        let measured = resolved.measure(
            in: CGSize(width: 220, height: 30)
        )
        let background = CGRect(
            x: point.x - measured.width / 2 - 4,
            y: point.y - measured.height / 2 - 2,
            width: measured.width + 8,
            height: measured.height + 4
        )

        guard !occupied.contains(where: { $0.intersects(background) }) else {
            return
        }

        context.fill(
            Path(roundedRect: background, cornerRadius: 5),
            with: .color(Color.black.opacity(0.34))
        )
        context.draw(resolved, at: point, anchor: .center)
        occupied.append(background)
    }

    private func regionColor(index: Int) -> Color {
        let palette = [
            Color(red: 0.15, green: 0.52, blue: 0.62),
            Color(red: 0.18, green: 0.45, blue: 0.58),
            Color(red: 0.24, green: 0.55, blue: 0.50),
            Color(red: 0.31, green: 0.47, blue: 0.62)
        ]
        return palette[index % palette.count].opacity(
            isRegionMode ? 0.88 : 0.58
        )
    }

    private func localized(_ english: String, _ chinese: String) -> String {
        languageCode == "zh" ? chinese : english
    }
}

private struct MapProjection {
    let center: GlobeCoordinate
    let viewport: CGSize
    let zoom: Double
    let offset: CGSize
    let baseScale: Double

    init(
        data: CountryMapData,
        viewport: CGSize,
        zoom: Double,
        offset: CGSize
    ) {
        center = GlobeCoordinate(
            latitude: data.country.centerLatitude,
            longitude: data.country.centerLongitude
        )
        self.viewport = viewport
        self.zoom = zoom
        self.offset = offset

        let coordinates = data.countryPolygons.flatMap { polygon in
            polygon.rings.flatMap { $0 }
        }
        var minimumX = Double.infinity
        var maximumX = -Double.infinity
        var minimumY = Double.infinity
        var maximumY = -Double.infinity

        for coordinate in coordinates {
            let point = Self.mapCoordinate(
                coordinate,
                center: center
            )
            minimumX = min(minimumX, point.x)
            maximumX = max(maximumX, point.x)
            minimumY = min(minimumY, point.y)
            maximumY = max(maximumY, point.y)
        }

        let extent = max(
            max(maximumX - minimumX, maximumY - minimumY),
            0.01
        )
        baseScale = Double(min(viewport.width, viewport.height))
            * 0.76 / extent
    }

    func point(for coordinate: GlobeCoordinate) -> CGPoint {
        let raw = Self.mapCoordinate(coordinate, center: center)
        let scale = baseScale * zoom

        return CGPoint(
            x: viewport.width / 2 + offset.width + raw.x * scale,
            y: viewport.height / 2 + offset.height - raw.y * scale
        )
    }

    func contains(_ point: CGPoint, padding: CGFloat) -> Bool {
        CGRect(origin: .zero, size: viewport)
            .insetBy(dx: -padding, dy: -padding)
            .contains(point)
    }

    private static func mapCoordinate(
        _ coordinate: GlobeCoordinate,
        center: GlobeCoordinate
    ) -> (x: Double, y: Double) {
        var longitudeDelta = coordinate.longitude - center.longitude
        if longitudeDelta > 180 {
            longitudeDelta -= 360
        } else if longitudeDelta < -180 {
            longitudeDelta += 360
        }

        let centerLatitudeRadians = center.latitude * .pi / 180
        let x = longitudeDelta * .pi / 180
            * cos(centerLatitudeRadians)
        let y = mercator(coordinate.latitude)
            - mercator(center.latitude)
        return (x, y)
    }

    private static func mercator(_ latitude: Double) -> Double {
        let clamped = min(max(latitude, -85), 85)
        let radians = clamped * .pi / 180
        return log(tan(.pi / 4 + radians / 2))
    }
}
