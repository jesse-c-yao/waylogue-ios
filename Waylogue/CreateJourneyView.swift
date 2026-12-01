import SwiftUI
import WaylogueData

struct CreateJourneyView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var destination = ""
    @State private var startDate = Date()
    @State private var endDate = Calendar.current.date(
        byAdding: .day,
        value: 3,
        to: Date()
    ) ?? Date()
    @State private var companions = ""
    @State private var notes = ""

    let onSave: (Journey) -> Void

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

                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 120)
                }
            }
            .navigationTitle("New Journey")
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
                    .disabled(
                        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
        }
    }

    private func save() {
        let parsedCompanions = companions
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let journey = Journey(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            destination: destination.trimmingCharacters(in: .whitespacesAndNewlines),
            startDate: startDate,
            endDate: endDate,
            companions: parsedCompanions,
            notes: notes
        )

        onSave(journey)
        dismiss()
    }
}
