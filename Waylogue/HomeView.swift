import SwiftUI
import UniformTypeIdentifiers

enum HomeMode: String, CaseIterable, Identifiable {
    case earth
    case journey

    var id: String { rawValue }
}

struct HomeView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel
    @State private var mode: HomeMode = .earth
    @State private var isCreatingJourney = false
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument = WaylogueArchiveDocument(data: Data())

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("View", selection: $mode) {
                    Text(copy.home.earth).tag(HomeMode.earth)
                    Text(copy.home.journey).tag(HomeMode.journey)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 12)

                Group {
                    switch mode {
                    case .earth:
                        EarthView()
                    case .journey:
                        JourneyListView()
                    }
                }
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            exportAtlas()
                        } label: {
                            Label("Export Atlas", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            isImporting = true
                        } label: {
                            Label("Import Atlas", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isCreatingJourney = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Create journey")
                }
            }
            .sheet(isPresented: $isCreatingJourney) {
                JourneyEditorView { journey in
                    Task {
                        await model.add(journey)
                    }
                }
            }
            .fileExporter(
                isPresented: $isExporting,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "waylogue-atlas"
            ) { result in
                if case let .failure(error) = result {
                    model.errorMessage = error.localizedDescription
                }
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                importAtlas(result)
            }
            .alert(
                "Unable to load journeys",
                isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    model.errorMessage = nil
                }
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
        .tint(AppTheme.accent)
    }

    private func exportAtlas() {
        Task {
            guard let data = await model.exportArchive() else {
                return
            }

            exportDocument = WaylogueArchiveDocument(data: data)
            isExporting = true
        }
    }

    private func importAtlas(_ result: Result<[URL], Error>) {
        Task {
            do {
                guard let url = try result.get().first else {
                    return
                }

                let accessed = url.startAccessingSecurityScopedResource()
                defer {
                    if accessed {
                        url.stopAccessingSecurityScopedResource()
                    }
                }

                let data = try Data(contentsOf: url)
                _ = await model.importArchive(data)
            } catch {
                model.errorMessage = error.localizedDescription
            }
        }
    }
}
