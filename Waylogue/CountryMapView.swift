import SwiftUI
import WaylogueData

struct CountryMapView: View {
    @EnvironmentObject private var model: AppModel
    let country: MapCountry
    @State private var selectedJourney: Journey?
    @State private var showCredits = false
    @State private var extraCities: [AtlasCity] = []
    @State private var extraJourneyIDs: [String: Journey.ID] = [:]

    private var journeys: [Journey] {
        model.journeys.filter { $0.countryCode == country.id }
    }

    private var cities: [AtlasCity] { GlobalAtlas.cities(in: country.alpha2) }
    private var homeCityID: String? {
        country.id == model.profile.homeCountry.id ? model.profile.homeCity?.id : nil
    }

    private var visited: [String: Journey.ID] {
        var result = extraJourneyIDs
        for journey in journeys {
            if let city = GlobalAtlas.city(for: journey) { result[city.id] = journey.id }
        }
        return result
    }

    private var isChinese: Bool { AppCopyProvider.currentLanguageCode == "zh" }

    var body: some View {
        Group {
            CountryAtlasMap(
                countryCode: country.alpha2,
                fallbackCenter: country.coordinate,
                cities: cities + extraCities,
                visitedIDs: Set(visited.keys).union([homeCityID].compactMap { $0 }),
                homeCityID: homeCityID,
                onCityTap: { id in
                    if let journeyID = visited[id] {
                        selectedJourney = journeys.first { $0.id == journeyID }
                    }
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottomLeading) {
                    Link("GeoNames · Natural Earth", destination: URL(string: "https://www.geonames.org/")!)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                        .padding(5)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 4))
                        .padding(8)
                }
                .overlay(alignment: .topTrailing) {
                    Button {
                        showCredits = true
                    } label: {
                        Image(systemName: "info.circle.fill")
                            .font(.title3)
                            .foregroundStyle(AppTheme.secondaryText)
                            .padding(10)
                            .background(.regularMaterial, in: Circle())
                    }
                    .accessibilityLabel(isChinese ? "地图数据来源" : "Map data credits")
                    .padding()
                }
        }
        .task(id: journeys) {
            var additional: [AtlasCity] = []
            var links: [String: Journey.ID] = [:]
            var destinations: [String: String] = [:]
            for journey in journeys where GlobalAtlas.city(for: journey) == nil {
                guard !Task.isCancelled else { return }
                let key = GlobalAtlas.normalized(journey.destination)
                if let existing = destinations[key] {
                    links[existing] = journey.id
                    continue
                }
                guard let coordinate = await CityLocator.coordinate(
                    city: journey.destination, countryCode: country.id, countryCodeAlpha2: country.alpha2
                ) else { continue }
                let id = "journey-\(journey.id.uuidString)"
                additional.append(AtlasCity(id: id, country: country.alpha2, name: journey.destination,
                                            names: [:], rank: 0, lon: coordinate.longitude, lat: coordinate.latitude,
                                            province: nil))
                destinations[key] = id
                links[id] = journey.id
            }
            if !Task.isCancelled {
                extraCities = additional
                extraJourneyIDs = links
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 9) {
                Text(country.name).font(.headline)
                HStack(spacing: 14) {
                    if homeCityID != nil {
                        Label(isChinese ? "家乡" : "Home city", systemImage: "flag.fill")
                            .foregroundStyle(AppTheme.homeFlag)
                    }
                    Label(isChinese ? "去过" : "Visited", systemImage: "flag.fill")
                        .foregroundStyle(AppTheme.journeyFlag)
                    Label(isChinese ? "未去过" : "Not visited", systemImage: "circle.fill")
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
                if cities.isEmpty {
                    Text(isChinese ? "暂无城市点位数据。" : "No city points available for this country.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
                if GlobalAtlas.geometryURL(for: country.alpha2) == nil {
                    Text(isChinese ? "暂无此地区的边界数据。" : "Boundary data is unavailable for this area.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
                if journeys.isEmpty {
                    Text(isChinese ? "这里还没有旅程。" : "No journeys here yet.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.secondaryText)
                } else {
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(journeys) { journey in
                                NavigationLink {
                                    JourneyDetailView(journeyID: journey.id)
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(journey.title).font(.subheadline.weight(.semibold))
                                        Text(journey.destination).font(.caption)
                                    }
                                    .foregroundStyle(AppTheme.primaryText)
                                    .padding(10)
                                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    if journeys.contains(where: { GlobalAtlas.city(for: $0) == nil && extraJourneyIDs.values.contains($0.id) == false }) {
                        Text(isChinese ? "部分目的地暂未定位到地图。" : "Some destinations could not be located on the map.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(.ultraThinMaterial)
        }
        .navigationDestination(item: $selectedJourney) { journey in
            JourneyDetailView(journeyID: journey.id)
        }
        .alert(isChinese ? "地图数据来源" : "Map data credits", isPresented: $showCredits) {
            Link("GeoNames", destination: URL(string: "https://www.geonames.org/")!)
            Link("Natural Earth", destination: URL(string: "https://www.naturalearthdata.com/about/terms-of-use/")!)
            Button(isChinese ? "关闭" : "Close", role: .cancel) {}
        } message: {
            Text("City data: GeoNames, CC BY 4.0. Boundaries: Natural Earth, public domain.")
        }
        .navigationTitle(country.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
