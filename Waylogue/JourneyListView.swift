import SwiftUI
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
                    JourneyRow(journey: journey)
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
        VStack(alignment: .leading, spacing: 8) {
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
        .padding(.vertical, 6)
    }
}
