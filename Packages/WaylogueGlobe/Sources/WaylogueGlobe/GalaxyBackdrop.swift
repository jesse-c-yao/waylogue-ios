import SwiftUI

struct GalaxyBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.008, green: 0.016, blue: 0.045),
                        Color(red: 0.025, green: 0.065, blue: 0.14),
                        Color(red: 0.012, green: 0.025, blue: 0.065)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.10, green: 0.38, blue: 0.82)
                                    .opacity(0.28),
                                Color(red: 0.18, green: 0.12, blue: 0.42)
                                    .opacity(0.16),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size.width * 0.6
                        )
                    )
                    .frame(
                        width: size.width * 1.35,
                        height: size.height * 0.62
                    )
                    .rotationEffect(.degrees(-18))
                    .offset(
                        x: -size.width * 0.12,
                        y: -size.height * 0.08
                    )
                    .blur(radius: 24)
                    .blendMode(.screen)

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.46, green: 0.20, blue: 0.72)
                                    .opacity(0.17),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size.width * 0.42
                        )
                    )
                    .frame(
                        width: size.width * 1.1,
                        height: size.height * 0.42
                    )
                    .rotationEffect(.degrees(32))
                    .offset(
                        x: size.width * 0.26,
                        y: size.height * 0.26
                    )
                    .blur(radius: 30)
                    .blendMode(.screen)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.16, green: 0.68, blue: 0.96)
                                    .opacity(0.24),
                                .clear
                            ],
                            center: .center,
                            startRadius: 20,
                            endRadius: size.width * 0.55
                        )
                    )
                    .frame(
                        width: min(size.width, size.height) * 0.92,
                        height: min(size.width, size.height) * 0.92
                    )
                    .position(
                        x: size.width / 2,
                        y: size.height * 0.48
                    )
                    .blendMode(.screen)

                Canvas { context, canvasSize in
                    var generator = StarGenerator(seed: 0xA17E_5EED)

                    for index in 0..<185 {
                        let x = CGFloat(generator.nextUnit()) * canvasSize.width
                        let y = CGFloat(generator.nextUnit()) * canvasSize.height
                        let radius = CGFloat(0.35 + generator.nextUnit() * 1.15)
                        let opacity = 0.18 + generator.nextUnit() * 0.72
                        let color = starColor(index: index, opacity: opacity)
                        let starRect = CGRect(
                            x: x - radius,
                            y: y - radius,
                            width: radius * 2,
                            height: radius * 2
                        )

                        context.fill(
                            Path(ellipseIn: starRect),
                            with: .color(color)
                        )

                        guard index.isMultiple(of: 23) else {
                            continue
                        }

                        let arm = radius * 3.2
                        var sparkle = Path()
                        sparkle.move(to: CGPoint(x: x - arm, y: y))
                        sparkle.addLine(to: CGPoint(x: x + arm, y: y))
                        sparkle.move(to: CGPoint(x: x, y: y - arm))
                        sparkle.addLine(to: CGPoint(x: x, y: y + arm))
                        context.stroke(
                            sparkle,
                            with: .color(color.opacity(opacity * 0.62)),
                            lineWidth: 0.55
                        )
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func starColor(index: Int, opacity: Double) -> Color {
        switch index % 9 {
        case 0:
            return Color(red: 1.0, green: 0.86, blue: 0.62)
                .opacity(opacity)
        case 1, 2:
            return Color(red: 0.68, green: 0.84, blue: 1.0)
                .opacity(opacity)
        default:
            return Color.white.opacity(opacity)
        }
    }
}

private struct StarGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }

    mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
