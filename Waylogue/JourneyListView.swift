import SwiftUI
import UIKit
import WaylogueData

struct JourneyListView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel

    var cityID: JourneyCityID?

    private var journeys: [Journey] {
        guard let cityID else { return model.journeys }
        return model.journeys.filter { GlobalAtlas.identity(for: $0) == cityID }
    }

    private var visitedCountries: Set<String> {
        var codes = Set<String>()
        for journey in journeys {
            let alpha2 = journey.countryCodeAlpha2.flatMap { $0.isEmpty ? nil : $0 }
                ?? CountryCodes.alpha2(forAlpha3: journey.countryCode ?? "")
            if let alpha2 { codes.insert(alpha2) }
        }
        return codes
    }

    private var visitedCities: Set<JourneyCityID> {
        Set(journeys.compactMap { GlobalAtlas.identity(for: $0) })
    }

    private var explorationPercent: Int {
        guard GlobalAtlas.countryCount > 0 else { return 0 }
        let ratio = Double(visitedCountries.count) / Double(GlobalAtlas.countryCount)
        return min(100, Int((ratio * 100).rounded()))
    }

    private var zh: Bool { AppCopyProvider.currentLanguageCode == "zh" }

    var body: some View {
        ZStack {
            StarryBackground()

            VStack(spacing: 0) {
                if cityID == nil {
                    summaryHeader
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                }

                if journeys.isEmpty {
                    ContentUnavailableView(
                        copy.home.journey,
                        systemImage: "suitcase.rolling",
                        description: Text(copy.home.journeyEmpty)
                    )
                    .foregroundStyle(AppTheme.primaryText)
                } else {
                    List(journeys) { journey in
                        NavigationLink(value: journey.id) {
                            JourneyRow(
                                journey: journey,
                                isHomeCountry: journey.countryCode == model.profile.homeCountry.id
                            )
                        }
                        .listRowBackground(AppTheme.surface.opacity(0.55))
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .navigationDestination(for: Journey.ID.self) { id in
            JourneyDetailView(journeyID: id)
        }
    }

    private var summaryHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(zh
                 ? "已去过 \(visitedCountries.count) 个国家，\(visitedCities.count) 个城市"
                 : "Visited \(visitedCountries.count) countries and \(visitedCities.count) cities")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.primaryText)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(zh ? "世界探索度" : "World exploration")
                    .foregroundStyle(AppTheme.secondaryText)
                Text("\(explorationPercent)%（\(visitedCountries.count) / \(GlobalAtlas.countryCount)）")
                    .foregroundStyle(AppTheme.accent)
            }
            .font(.footnote)

            ProgressView(value: Double(visitedCountries.count), total: Double(GlobalAtlas.countryCount))
                .tint(AppTheme.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppTheme.surface.opacity(0.55), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct JourneyRow: View {
    let journey: Journey
    let isHomeCountry: Bool

    var body: some View {
        HStack(spacing: 12) {
            if isHomeCountry {
                Image(systemName: "house.fill")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 34)
            } else {
                Text(flagEmoji)
                    .font(.system(size: 26))
                    .frame(width: 34)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(journey.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
                Text(noteText)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var noteText: String {
        let trimmed = journey.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return " " }
        return String(trimmed.prefix(60))
    }

    private var flagEmoji: String {
        guard let alpha2 = primaryAlpha2 else { return "🏳️" }
        let letters = alpha2.uppercased().unicodeScalars.filter { (65...90).contains($0.value) }
        guard letters.count == 2 else { return "🏳️" }
        let base: UInt32 = 127397
        var result = ""
        result.unicodeScalars.append(contentsOf: letters.map { UnicodeScalar(base + $0.value)! })
        return result
    }

    private var primaryAlpha2: String? {
        if let alpha2 = journey.countryCodeAlpha2, !alpha2.isEmpty { return alpha2 }
        if let first = journey.resolvedStops.first, !first.countryCodeAlpha2.isEmpty {
            return first.countryCodeAlpha2
        }
        return CountryCodes.alpha2(forAlpha3: journey.countryCode ?? "")
    }
}
