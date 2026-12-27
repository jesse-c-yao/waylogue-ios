import MapboxMaps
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
                        journey.placeName,
                        systemImage: "mappin.and.ellipse"
                    )
                    .font(.headline)
                    .foregroundStyle(AppTheme.accent)
                }

                if WaylogueMapStyle.hasToken {
                    CityJourneyMapPreview(journey: journey)
                }

                let zh = AppCopyProvider.currentLanguageCode == "zh"
                if journey.startDate != nil || journey.endDate != nil {
                    HStack(spacing: 14) {
                        if let start = journey.startDate {
                            detailCard(title: zh ? "开始" : "From", value: start.description)
                        }
                        if let end = journey.endDate {
                            detailCard(title: zh ? "结束" : "To", value: end.description)
                        }
                    }
                }

                if let duration = journey.durationLabel {
                    detailCard(title: zh ? "时长" : "Duration", value: duration)
                }

                if !journey.companions.isEmpty {
                    detailSection(
                        title: zh ? "同行人" : "Companions",
                        body: journey.companions.joined(separator: ", ")
                    )
                }

                if !journey.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    detailSection(title: zh ? "备注" : "Notes", body: journey.notes)
                }
                if let article = journey.article, !article.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    detailSection(title: zh ? "文章" : "Article", body: article)
                }
                if let photos = journey.photoIDs, !photos.isEmpty {
                    detailCard(title: zh ? "照片" : "Photos", value: String(photos.count))
                }
                if let videos = journey.videoIDs, !videos.isEmpty {
                    detailCard(title: zh ? "视频" : "Videos", value: String(videos.count))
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
        .fullScreenCover(isPresented: $isEditing) {
            JourneyEditorView(journey: journey)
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

}

private struct CityJourneyMapPreview: View {
    let journey: Journey
    @State private var coordinate: CLLocationCoordinate2D?

    var body: some View {
        Group {
            if let coordinate {
                Map(initialViewport: .camera(center: coordinate, zoom: 8)) {
                    MapViewAnnotation(coordinate: coordinate) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.title)
                            .foregroundStyle(AppTheme.accent)
                    }
                }
                .cameraBounds(CameraBoundsOptions(maxZoom: 10.5))
                .mapStyle(.standard(
                    showPointOfInterestLabels: false,
                    showTransitLabels: false,
                    showPlaceLabels: false,
                    showRoadLabels: false,
                    showPedestrianRoads: false
                ))
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .allowsHitTesting(false)
            }
        }
        .task(id: journey) {
            if let city = GlobalAtlas.city(for: journey) {
                coordinate = city.coordinate
            } else if let country = journey.countryCode {
                coordinate = await CityLocator.coordinate(
                    city: journey.destination, countryCode: country,
                    countryCodeAlpha2: journey.countryCodeAlpha2
                )
            }
        }
    }
}
