import SwiftUI
import UIKit
import WaylogueData

struct JourneyListView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            if model.journeys.isEmpty {
                ContentUnavailableView(
                    copy.home.journey,
                    systemImage: "suitcase.rolling",
                    description: Text(copy.home.journeyEmpty)
                )
                .foregroundStyle(AppTheme.primaryText)
            } else {
                List(model.journeys) { journey in
                    NavigationLink {
                        JourneyDetailView(journeyID: journey.id)
                    } label: {
                        JourneyRow(journey: journey)
                    }
                    .listRowBackground(AppTheme.surface)
                }
                .scrollContentBackground(.hidden)
            }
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

                Label(journey.destination, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)

                Text(
                    journey.startDate.formatted(date: .abbreviated, time: .omitted)
                    + " – "
                    + journey.endDate.formatted(date: .abbreviated, time: .omitted)
                )
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .padding(.vertical, 6)
    }
}
