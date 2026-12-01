import MapKit
import SwiftUI
import UIKit
import WaylogueData

struct JourneyDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel

    let journeyID: Journey.ID

    @State private var isEditing = false
    @State private var isConfirmingDelete = false

    private var journey: Journey? {
        model.journeys.first(where: { $0.id == journeyID })
    }

    var body: some View {
        Group {
            if let journey {
                detail(for: journey)
            } else {
                ContentUnavailableView(
                    "Journey unavailable",
                    systemImage: "exclamationmark.triangle"
                )
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
    }

    private func detail(for journey: Journey) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let coverImageData = journey.coverImageData,
                   let image = UIImage(data: coverImageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 250)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(journey.title)
                        .font(.largeTitle.bold())
                        .foregroundStyle(AppTheme.primaryText)

                    Label(
                        journey.destination,
                        systemImage: "mappin.and.ellipse"
                    )
                    .font(.headline)
                    .foregroundStyle(AppTheme.accent)
                }

                if let coordinate = coordinate(for: journey) {
                    Map(
                        initialPosition: .region(
                            MKCoordinateRegion(
                                center: coordinate,
                                span: MKCoordinateSpan(
                                    latitudeDelta: 4,
                                    longitudeDelta: 4
                                )
                            )
                        )
                    ) {
                        Marker(journey.title, coordinate: coordinate)
                            .tint(AppTheme.accent)
                    }
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .allowsHitTesting(false)
                }

                HStack(spacing: 14) {
                    detailCard(
                        title: "From",
                        value: journey.startDate.formatted(
                            date: .abbreviated,
                            time: .omitted
                        )
                    )
                    detailCard(
                        title: "To",
                        value: journey.endDate.formatted(
                            date: .abbreviated,
                            time: .omitted
                        )
                    )
                }

                if !journey.companions.isEmpty {
                    detailSection(
                        title: "Companions",
                        body: journey.companions.joined(separator: ", ")
                    )
                }

                if !journey.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    detailSection(title: "Notes", body: journey.notes)
                }
            }
            .padding()
        }
        .navigationTitle(journey.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    isEditing = true
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    isConfirmingDelete = true
                } label: {
                    Image(systemName: "trash")
                }
                .tint(AppTheme.danger)
            }
        }
        .sheet(isPresented: $isEditing) {
            JourneyEditorView(journey: journey) { updated in
                Task {
                    await model.update(updated)
                }
            }
        }
        .confirmationDialog(
            "Delete this journey?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Journey", role: .destructive) {
                Task {
                    if await model.delete(journey) {
                        dismiss()
                    }
                }
            }
        } message: {
            Text("This removes the journey and its local data from this device.")
        }
    }

    private func detailSection(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(AppTheme.secondaryText)

            Text(body)
                .foregroundStyle(AppTheme.primaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func detailCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1)
                .foregroundStyle(AppTheme.secondaryText)
            Text(value)
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func coordinate(
        for journey: Journey
    ) -> CLLocationCoordinate2D? {
        guard let latitude = journey.latitude,
              let longitude = journey.longitude else {
            return nil
        }

        return CLLocationCoordinate2D(
            latitude: latitude,
            longitude: longitude
        )
    }
}
