import SwiftUI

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
}
