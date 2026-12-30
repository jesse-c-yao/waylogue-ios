import SwiftUI

enum AppTheme {
    static let background = Color(red: 0.04, green: 0.06, blue: 0.09)
    static let surface = Color(red: 0.09, green: 0.11, blue: 0.16)
    static let primaryText = Color(red: 0.96, green: 0.95, blue: 0.91)
    static let secondaryText = Color(red: 0.67, green: 0.69, blue: 0.74)
    static let homeFlag = Color(red: 0.11, green: 0.35, blue: 0.78)
    static let journeyFlag = Color(red: 0.73, green: 0.13, blue: 0.23)
    static let accent = Color(red: 0.45, green: 0.78, blue: 0.69)
    static let ocean = Color(red: 0.06, green: 0.23, blue: 0.35)
    static let land = Color(red: 0.31, green: 0.57, blue: 0.42)
    static let danger = Color(red: 0.9, green: 0.35, blue: 0.35)
}

/// A dark starry-ocean backdrop shared by the globe and journey pages.
struct StarryBackground: View {
    private static let stars: [Star] = {
        var rng = SeededRandom(seed: 2024)
        return (0..<90).map { _ in
            Star(
                x: rng.next(),
                y: rng.next(),
                radius: 0.5 + rng.next() * 1.2,
                opacity: 0.2 + rng.next() * 0.55
            )
        }
    }()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppTheme.background, AppTheme.ocean.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            Canvas { context, size in
                for star in Self.stars {
                    let rect = CGRect(
                        x: star.x * size.width,
                        y: star.y * size.height,
                        width: star.radius,
                        height: star.radius
                    )
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(star.opacity)))
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct Star {
    let x: Double
    let y: Double
    let radius: Double
    let opacity: Double
}

private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double((state >> 11) & 0x1FFF_FFFF) / Double(0x1FFF_FFFF)
    }
}
