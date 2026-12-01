import PhotosUI
import SwiftUI
import UIKit
import WaylogueData

struct JourneyEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var destination: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var companions: String
    @State private var notes: String
    @State private var coverImageData: Data?
    @State private var selectedPhotoItem: PhotosPickerItem?

    private let existingJourney: Journey?
    private let onSave: (Journey) -> Void

    init(
        journey: Journey? = nil,
        onSave: @escaping (Journey) -> Void
    ) {
        existingJourney = journey
        self.onSave = onSave

        _title = State(initialValue: journey?.title ?? "")
        _destination = State(initialValue: journey?.destination ?? "")
        _startDate = State(initialValue: journey?.startDate ?? Date())
        _endDate = State(
            initialValue: journey?.endDate
                ?? Calendar.current.date(byAdding: .day, value: 3, to: Date())
                ?? Date()
        )
        _companions = State(
            initialValue: journey?.companions.joined(separator: ", ") ?? ""
        )
        _notes = State(initialValue: journey?.notes ?? "")
        _coverImageData = State(initialValue: journey?.coverImageData)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Journey") {
                    TextField("Title", text: $title)
                    TextField("Destination", text: $destination)
                }

                Section("Dates") {
                    DatePicker(
                        "From",
                        selection: $startDate,
                        displayedComponents: .date
                    )
                    DatePicker(
                        "To",
                        selection: $endDate,
                        in: startDate...,
                        displayedComponents: .date
                    )
                }

                Section("People") {
                    TextField("Companions, separated by commas", text: $companions)
                }

                Section("Cover photo") {
                    if let coverImageData,
                       let image = UIImage(data: coverImageData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 190)
                            .clipShape(RoundedRectangle(cornerRadius: 14))

                        Button("Remove photo", role: .destructive) {
                            self.coverImageData = nil
                            selectedPhotoItem = nil
                        }
                    }

                    PhotosPicker(
                        selection: $selectedPhotoItem,
                        matching: .images
                    ) {
                        Label(
                            coverImageData == nil ? "Choose photo" : "Change photo",
                            systemImage: "photo"
                        )
                    }
                }

                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 140)
                }
            }
            .navigationTitle(existingJourney == nil ? "New Journey" : "Edit Journey")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(isSaveDisabled)
                }
            }
            .task(id: selectedPhotoItem) {
                await loadSelectedPhoto()
            }
        }
    }

    private var isSaveDisabled: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        || destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        let parsedCompanions = companions
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let journey = Journey(
            id: existingJourney?.id ?? UUID(),
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            destination: destination.trimmingCharacters(in: .whitespacesAndNewlines),
            startDate: startDate,
            endDate: endDate,
            companions: parsedCompanions,
            notes: notes,
            coverImageData: coverImageData,
            createdAt: existingJourney?.createdAt ?? Date()
        )

        onSave(journey)
        dismiss()
    }

    private func loadSelectedPhoto() async {
        guard let selectedPhotoItem,
              let rawData = try? await selectedPhotoItem.loadTransferable(type: Data.self),
              let image = UIImage(data: rawData) else {
            return
        }

        let targetSize = CGSize(width: 1_600, height: 1_600)
        let resized = image.preparingThumbnail(of: targetSize) ?? image
        coverImageData = resized.jpegData(compressionQuality: 0.82)
    }
}
