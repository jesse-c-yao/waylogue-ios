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

    var body: some View {
        Group {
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
                        JourneyRow(journey: journey)
                    }
                    .listRowBackground(AppTheme.surface)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationDestination(for: Journey.ID.self) { id in
            JourneyDetailView(journeyID: id)
        }
    }
}

private struct JourneyRow: View {
    let journey: Journey

    var body: some View {
        HStack(spacing: 12) {
            if let data = journey.coverImageData,
               let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 66, height: 66)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppTheme.background)
                    .frame(width: 66, height: 66)
                    .overlay {
                        Image(systemName: "map")
                            .foregroundStyle(AppTheme.accent)
                    }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(journey.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.primaryText)

                if journey.customTitle != nil {
                    Label(journey.placeName, systemImage: "mappin.and.ellipse")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.secondaryText)

                    if let dates = journey.dateText {
                        Text(dates)
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }
}
