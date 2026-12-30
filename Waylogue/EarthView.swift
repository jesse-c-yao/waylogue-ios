import MapboxMaps
import SwiftUI
import WaylogueData

struct EarthView: View {
    private let copy = AppCopyProvider.current.waylogue
    private var isChinese: Bool { AppCopyProvider.currentLanguageCode == "zh" }

    @EnvironmentObject private var model: AppModel
    @State private var globePins: [GlobePin] = []
    @State private var visibleFlags = Set<GlobePin.ID>()
    @State private var mapSize = CGSize.zero
    @State private var flagRevision = 0
    @State private var viewport: Viewport = .camera(
        center: CLLocationCoordinate2D(latitude: 30, longitude: 105),
        zoom: 1.65,
        bearing: 0,
        pitch: 0
    )
    @State private var showImportantNotes = false
    @State private var focusRequest = 0
    @Binding var selectedCountry: MapCountry?
    @State private var selectedCity: GlobePin?

    var body: some View {
        ZStack(alignment: .top) {
            if WaylogueMapStyle.hasToken {
                map
                    .ignoresSafeArea(edges: .bottom)
            } else {
                missingTokenView
            }

            if model.journeys.isEmpty {
                VStack {
                    Spacer()
                    Text(copy.home.journeyEmpty)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 26)
                }
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Button { showImportantNotes = true } label: {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.secondaryText)
                    .padding(10)
                    .background(.regularMaterial, in: Circle())
            }
            .accessibilityLabel(isChinese ? "重要信息" : "Important notes")
            .padding()
        }
        .sheet(isPresented: $showImportantNotes) {
            ImportantNotesSheet()
        }
        .background(StarryBackground())
        .task(id: PinInput(journeys: model.journeys, home: model.profile.homeCity)) {
            let input = PinInput(journeys: model.journeys, home: model.profile.homeCity)
            let coordinates = await CityLocator.coordinates(for: input.journeys)
            guard !Task.isCancelled else { return }
            globePins = input.pins(homeCountry: model.profile.homeCountry.id, coordinates: coordinates)
            flagRevision += 1
        }
        .overlay(alignment: .bottom) {
            if let pin = selectedCity {
                CityQuickCard(pin: pin) {
                    withAnimation(.spring()) { selectedCity = nil }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 56)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var map: some View {
        MapReader { proxy in
            Map(viewport: $viewport) {
                StyleProjection(name: .globe)

                CountrySource()
                CountrySelectionLayer(
                    visits: CountryVisits(home: model.profile.homeCountry.id, codes: model.journeys.compactMap(\.countryCode)),
                    selected: selectedCountry?.id
                ) { country in
                    selectedCountry = country
                    if let map = proxy.map { focus(country, on: map) }
                }
                EarthCountryLabels()

                ForEvery(globePins.filter { visibleFlags.contains($0.id) }) { pin in
                    MapViewAnnotation(coordinate: pin.coordinate) {
                        Button {
                            openPin(pin)
                        } label: {
                            flag(isHome: pin.isHome)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(pin.title)
                    }
                }


            }
            .cameraBounds(CameraBoundsOptions(maxZoom: 9))
            .onMapIdle { _ in flagRevision += 1 }
            .onCameraChanged { _ in flagRevision += 1 }
            .mapStyle(.standard(
                showPointOfInterestLabels: false,
                showTransitLabels: false,
                showPlaceLabels: false,
                showRoadLabels: false,
                showPedestrianRoads: false,
                showAdminBoundaries: false,
                showHdRoads: false
            ))
            .ornamentOptions(OrnamentOptions(
                logo: .init(margins: .init(x: -10000, y: 0)),
                attributionButton: .init(margins: .init(x: -10000, y: 0))
            ))
            .overlay(alignment: .top) {
                journeyLegend {
                    selectedCountry = model.profile.homeCountry
                    if let map = proxy.map { focus(model.profile.homeCountry, on: map) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                mapSize = size
                flagRevision += 1
            }
            .task(id: flagRevision) {
                try? await Task.sleep(for: .milliseconds(140))
                guard !Task.isCancelled, let map = proxy.map else { return }
                updateFlags(on: map, revision: flagRevision)
            }
        }
    }

    private func openPin(_ pin: GlobePin) {
        withAnimation(.spring()) {
            selectedCity = pin
        }
        withViewportAnimation(.fly(duration: 0.8)) {
            viewport = .camera(center: pin.coordinate, zoom: 5, bearing: 0, pitch: 0)
        }
    }

    private func focus(_ country: MapCountry, on map: MapboxMap) {
        focusRequest += 1
        let request = focusRequest
        // The bundled bbox can omit whole islands. Use all country rings, never region borders.
        if let url = GlobalAtlas.geometryURL(for: country.alpha2),
           let data = try? Data(contentsOf: url),
           let collection = try? JSONDecoder().decode(FeatureCollection.self, from: data) {
            let rings = collection.features.filter {
                ($0.properties?["kind"] ?? nil)?.string == "country"
            }.flatMap { Self.exteriors($0.geometry) }
            if !rings.isEmpty {
                fit(rings, near: country.coordinate, on: map)
                return
            }
        }

        // Small countries may only be present in the Mapbox tiles.
        guard let data = try? JSONEncoder().encode(WaylogueMapStyle.countryFilter(code: country.id)),
              let filter = try? JSONSerialization.jsonObject(with: data) else {
            fly(to: country.coordinate, zoom: 8)
            return
        }
        let options = SourceQueryOptions(sourceLayerIds: ["country_boundaries"], filter: filter)
        _ = map.querySourceFeatures(for: WaylogueMapStyle.sourceID, options: options) { result in
            guard request == focusRequest else { return }
            let rings = (try? result.get())?.flatMap { Self.exteriors($0.queriedFeature.feature.geometry) } ?? []
            if rings.isEmpty {
                let city = GlobalAtlas.cities(in: country.alpha2).max { $0.rank < $1.rank }
                fly(to: city?.coordinate ?? country.coordinate, zoom: 8)
            } else {
                fit(rings, near: country.coordinate, on: map)
            }
        }
    }

    private static func exteriors(_ geometry: Geometry?) -> [[CLLocationCoordinate2D]] {
        switch geometry {
        case .polygon(let polygon): return [polygon.outerRing.coordinates]
        case .multiPolygon(let multi): return multi.polygons.map { $0.outerRing.coordinates }
        default: return []
        }
    }

    private func fit(_ rings: [[CLLocationCoordinate2D]], near tap: CLLocationCoordinate2D, on map: MapboxMap) {
        // Unwrap each ring continuously, then put its nearest world copy beside the tap.
        let parts = rings.compactMap { ring -> CGRect? in
            guard let first = ring.first else { return nil }
            var x = first.longitude
            var box = CGRect.null
            for point in ring {
                x += (point.longitude - x).remainder(dividingBy: 360)
                box = box.union(CGRect(x: x, y: point.latitude, width: 0, height: 0))
            }
            let worlds = ((tap.longitude - box.midX) / 360).rounded()
            return box.offsetBy(dx: worlds * 360, dy: 0)
        }
        func distance(_ box: CGRect) -> Double {
            hypot(max(box.minX - tap.longitude, tap.longitude - box.maxX, 0),
                  max(box.minY - tap.latitude, tap.latitude - box.maxY, 0))
        }
        guard let main = parts.min(by: { distance($0) < distance($1) }) else {
            fly(to: tap, zoom: 8)
            return
        }
        // Include neighbouring islands and peninsulas, excluding remote overseas territories.
        var box = main
        for _ in parts.indices {
            let nearby = box.insetBy(dx: -8, dy: -8)
            let expanded = parts.filter { nearby.intersects($0) }.reduce(box) { $0.union($1) }
            if expanded == box { break }
            box = expanded
        }
        let origin = box.midX
        let corners = [
            CLLocationCoordinate2D(latitude: box.minY, longitude: -box.width / 2),
            CLLocationCoordinate2D(latitude: box.maxY, longitude: box.width / 2)
        ]
        let padding = UIEdgeInsets(top: 78, left: 32, bottom: 58, right: 32)
        let camera = try? map.camera(for: corners, camera: CameraOptions(
            center: CLLocationCoordinate2D(latitude: box.midY, longitude: 0), bearing: 0, pitch: 0
        ), coordinatesPadding: padding, maxZoom: 9, offset: nil)
        let center = CLLocationCoordinate2D(latitude: camera?.center?.latitude ?? box.midY,
                                            longitude: (origin + 540).truncatingRemainder(dividingBy: 360) - 180)
        // Mapbox's planar fit can underestimate the width of low-latitude countries
        // during globe projection. Reserve space for the larger equatorial scale.
        let zoom = camera?.zoom ?? 4
        let globeWeight = min(1, max(0, 5 - zoom))
        let equatorialWeight = max(0, 1 - abs(box.midY) / 35)
        fly(to: center, zoom: zoom - 0.45 * globeWeight * equatorialWeight)
    }

    private func fly(to center: CLLocationCoordinate2D, zoom: CGFloat) {
        withViewportAnimation(.fly(duration: 0.95)) {
            viewport = .camera(center: center, zoom: min(9, max(0, zoom)), bearing: 0, pitch: 0)
        }
    }

    private func updateFlags(on map: MapboxMap, revision: Int) {
        let bounds = CGRect(origin: .zero, size: mapSize)
        let pins = globePins.filter { pin in
            let point = map.point(for: pin.coordinate)
            guard bounds.insetBy(dx: pin.isHome ? 10 : 16, dy: pin.isHome ? 10 : 14).contains(point) else { return false }
            // Reject points projected through the far side of the globe.
            let surface = map.coordinate(for: point)
            return abs(surface.latitude - pin.coordinate.latitude) < 0.1 &&
                abs((surface.longitude - pin.coordinate.longitude).remainder(dividingBy: 360)) < 0.1
        }
        let home = pins.first(where: { $0.isHome })
        let homeIDs = Set([home?.id].compactMap { $0 })
        if let home, !visibleFlags.contains(home.id) { visibleFlags.insert(home.id) }
        guard pins.count > homeIDs.count else {
            if visibleFlags != homeIDs { visibleFlags = homeIDs }
            return
        }

        // One query per settled camera. A country's geometry may be split across tiles.
        // A viewport query can return no features when its corners fall outside the globe.
        let codes = Set(pins.map { $0.countryCode })
        let filter = Exp(.all, WaylogueMapStyle.countryFilter, WaylogueMapStyle.visitedFilter(codes: codes))
        guard let data = try? JSONEncoder().encode(filter),
              let expression = try? JSONSerialization.jsonObject(with: data) else { return }
        let options = SourceQueryOptions(sourceLayerIds: ["country_boundaries"], filter: expression)
        _ = map.querySourceFeatures(for: WaylogueMapStyle.sourceID, options: options) { result in
            guard revision == flagRevision, case let .success(features) = result else { return }
            var polygons: [String: [Polygon]] = [:]
            for item in features {
                let feature = item.queriedFeature.feature
                guard let code = (feature.properties?["iso_3166_1_alpha_3"] ?? nil)?.string else { continue }
                switch feature.geometry {
                case .polygon(let polygon): polygons[code, default: []].append(polygon)
                case .multiPolygon(let multi): polygons[code, default: []] += multi.polygons
                default: break
                }
            }

            var next = homeIDs
            var occupied: [CGRect] = []
            if let home {
                let point = map.point(for: home.coordinate)
                occupied.append(CGRect(x: point.x - 22, y: point.y - 22, width: 44, height: 44))
            }
            for pin in pins where !pin.isHome {
                guard let land = polygons[pin.countryCode] else { continue }
                let point = map.point(for: pin.coordinate)
                let frame = CGRect(x: point.x - 18, y: point.y - 16, width: 36, height: 32)
                guard !occupied.contains(where: { $0.intersects(frame) }) else { continue }

                // Sample a 96 pt square (~three flag widths) in screen space.
                // Count land once across tile seams, excluding water and offscreen samples.
                var samples: [CGPoint] = []
                for x in stride(from: -42, through: 42, by: 12) {
                    for y in stride(from: -42, through: 42, by: 12) {
                        let sample = CGPoint(x: point.x + CGFloat(x), y: point.y + CGFloat(y))
                        if bounds.contains(sample) { samples.append(sample) }
                    }
                }
                // Hysteresis: show at 36% coverage and keep until below 27%.
                let required = visibleFlags.contains(pin.id) ? 17 : 23
                var hits = 0
                let coordinates = map.coordinates(for: samples)
                let projected = map.points(for: coordinates)
                for (coordinate, (sample, projectedPoint)) in zip(coordinates, zip(samples, projected)) {
                    // Screen points over the sky can snap to the horizon.
                    guard hypot(projectedPoint.x - sample.x,
                                projectedPoint.y - sample.y) < 1 else { continue }
                    if land.contains(where: { $0.contains(coordinate) }) { hits += 1 }
                    if hits >= required { break }
                }
                if hits >= required {
                    next.insert(pin.id)
                    occupied.append(frame)
                }
            }
            if next != visibleFlags { visibleFlags = next }
        }
    }

    private var missingTokenView: some View {
        ContentUnavailableView {
            Label("Mapbox access token required", systemImage: "globe.americas.fill")
        } description: {
            Text("Set MAPBOX_PUBLIC_TOKEN in the Waylogue target build settings to load the globe.")
        }
        .foregroundStyle(AppTheme.primaryText)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.background)
    }

    private func flag(isHome: Bool) -> some View {
        Image(systemName: "flag.fill")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isHome ? AppTheme.homeFlag : AppTheme.journeyFlag)
    }

    private func journeyLegend(onHome: @escaping () -> Void) -> some View {
        let isChinese = AppCopyProvider.currentLanguageCode == "zh"
        let green = Color(uiColor: WaylogueMapStyle.visitedGreen)
        return HStack(spacing: 10) {
            Button(action: onHome) {
                legendItem(
                    color: Color(uiColor: WaylogueMapStyle.homeBlue),
                    text: isChinese ? "家" : "Home"
                )
            }
            .buttonStyle(.plain)
            .allowsHitTesting(true)
            legendItem(color: green, text: isChinese ? "去过" : "Visited")
            HStack(spacing: 4) {
                flag(isHome: false)
                Text(AppCopyProvider.currentLanguageCode == "zh" ? "旅程" : "Journey")
            }
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
        }
    }
}

private struct PinInput: Equatable {
    let journeys: [Journey]
    let home: AtlasCity?

    func pins(homeCountry: String, coordinates: [Journey.ID: CLLocationCoordinate2D]) -> [GlobePin] {
        var pins: [GlobePin] = []
        var seen = Set<JourneyCityID>()
        if let home {
            let id = JourneyCityID(country: homeCountry, cityID: home.id, name: home.name)
            seen.insert(id)
            pins.append(GlobePin(id: id, coordinate: home.coordinate, title: home.displayName, isHome: true))
        }
        for journey in journeys {
            guard let id = GlobalAtlas.identity(for: journey), let coordinate = coordinates[journey.id],
                  seen.insert(id).inserted else { continue }
            let title = GlobalAtlas.city(for: journey)?.displayName ?? journey.destination
            pins.append(GlobePin(id: id, coordinate: coordinate, title: title, isHome: false))
        }
        return pins
    }
}

private struct GlobePin: Identifiable {
    let id: JourneyCityID
    let coordinate: CLLocationCoordinate2D
    let title: String
    let isHome: Bool
    var countryCode: String { id.country }
}

private struct CityQuickCard: View {
    @EnvironmentObject private var model: AppModel
    let pin: GlobePin
    let onClose: () -> Void
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    private var visits: [Journey] {
        model.journeys.filter { GlobalAtlas.identity(for: $0) == pin.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(pin.title, systemImage: pin.isHome ? "house.fill" : "flag.fill")
                    .font(.headline)
                    .foregroundStyle(Color(white: 0.10))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color(white: 0.30))
                }
                .buttonStyle(.plain)
            }

            if let latest = Journey.latestVisit(in: visits) {
                Text(latest.title)
                    .font(.title3.bold())
                    .foregroundStyle(Color(white: 0.10))
                    .lineLimit(2)

                let note = latest.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                if !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(Color(white: 0.30))
                        .lineLimit(3)
                }

                if let dates = latest.dateText {
                    Label(dates, systemImage: "calendar")
                        .font(.footnote)
                        .foregroundStyle(Color(white: 0.30))
                }

                if !latest.companions.isEmpty {
                    Label(latest.companions.joined(separator: "、"), systemImage: "person.2")
                        .font(.footnote)
                        .foregroundStyle(Color(white: 0.30))
                        .lineLimit(2)
                }
            } else {
                Text(zh ? "这里还没有旅程" : "No journeys here yet")
                    .font(.subheadline)
                    .foregroundStyle(Color(white: 0.30))
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
    }
}

private struct ImportantNote: Identifiable {
    let id = UUID()
    let title: String
    let body: String
}

private struct ImportantNotesSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    private var notes: [ImportantNote] {
        [
            ImportantNote(
                title: zh ? "本地存储" : "Local storage",
                body: zh
                    ? "个人资料和旅程保存在此设备上。删除并重新安装 Waylogue 可能导致数据丢失。"
                    : "Your profile and journeys are stored on this device. Deleting and reinstalling Waylogue may cause you to lose them."
            )
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(notes) { note in
                    DisclosureGroup {
                        Text(note.body)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                    } label: {
                        Text(note.title)
                            .font(.headline)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(zh ? "重要信息" : "Important notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(zh ? "完成" : "Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct CityPreviewSheet: View {
    @EnvironmentObject private var model: AppModel
    @State private var path = NavigationPath()
    private static let compact = PresentationDetent.height(212)
    @State private var detent = compact
    let pin: GlobePin
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    var body: some View {
        let visits = model.journeys.filter { GlobalAtlas.identity(for: $0) == pin.id }
        NavigationStack(path: $path) {
            Group {
                if let latest = Journey.latestVisit(in: visits) {
                    Button {
                        showVisits()
                    } label: {
                        preview(latest, count: visits.count)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(zh ? "查看此城市的全部旅程" : "View all journeys in this city")
                } else {
                    VStack(spacing: 10) {
                        Label(pin.title, systemImage: pin.isHome ? "house.fill" : "flag.fill")
                            .font(.headline)
                        Text(zh ? "这里还没有旅程" : "No journeys here yet").foregroundStyle(.secondary)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: JourneyCityID.self) { city in
                JourneyListView(cityID: city)
                    .background(AppTheme.background.ignoresSafeArea())
                    .navigationTitle(pin.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
            }
        }
        .presentationDetents([Self.compact, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .onChange(of: path.count) { if path.isEmpty { detent = Self.compact } }
    }

    private func showVisits() {
        detent = .large
        path.append(pin.id)
    }

    private func preview(_ journey: Journey, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(pin.title)
                Spacer()
                Text(zh ? "\(count) 次旅程" : (count == 1 ? "1 journey" : "\(count) journeys"))
                Image(systemName: "chevron.right")
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            Text(journey.title.isEmpty ? pin.title : journey.title)
                .font(.title3.bold())
                .lineLimit(2)
            if let dates = journey.dateText, journey.customTitle != nil {
                Text(dates).font(.subheadline).foregroundStyle(.secondary)
            }
            let notes = journey.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !notes.isEmpty {
                Text(notes).font(.body).lineLimit(2)
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
