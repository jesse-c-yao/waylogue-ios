import SwiftUI

struct RootView: View {
    @StateObject private var model = AppModel()
    @State private var isHomeVisible = false
    @State private var didStart = false

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            if isHomeVisible {
                HomeView()
                    .environmentObject(model)
                    .transition(.opacity)
            } else {
                SplashView()
                    .transition(.opacity)
            }
        }
        .task {
            guard !didStart else { return }
            didStart = true

            await model.load()
            try? await Task.sleep(nanoseconds: 1_200_000_000)

            withAnimation(.easeOut(duration: 0.45)) {
                isHomeVisible = true
            }
        }
    }
}

private struct SplashView: View {
    private let copy = AppCopyProvider.current.waylogue

    var body: some View {
        VStack(spacing: 14) {
            Spacer()

            Text(copy.brand.english)
                .font(.system(.largeTitle, design: .serif, weight: .semibold))
                .tracking(4)
                .foregroundStyle(AppTheme.primaryText)

            Text(copy.brand.chinese)
                .font(.title3)
                .foregroundStyle(AppTheme.secondaryText)

            ProgressView()
                .tint(AppTheme.accent)
                .padding(.top, 18)

            Text(copy.splash.loading)
                .font(.footnote)
                .foregroundStyle(AppTheme.secondaryText)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RadialGradient(
                colors: [
                    AppTheme.surface,
                    AppTheme.background
                ],
                center: .center,
                startRadius: 40,
                endRadius: 520
            )
            .ignoresSafeArea()
        )
    }
}
