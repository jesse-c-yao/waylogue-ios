import UIKit

enum PoliticalGlobeRenderer {
    private enum CountryFillState {
        case homeCountry
        case visitedOtherCountry
        case unvisitedOtherCountry
    }

    private static let width = 3_072
    private static let height = 1_536
    private static let cache = NSCache<NSString, UIImage>()

    static func render(
        language: String,
        visitedCountryCodes: Set<String>,
        maxRank: Int
    ) -> UIImage? {
        let sortedCodes = visitedCountryCodes.sorted().joined(separator: ",")
        let cacheKey = "\(language)-\(maxRank)-\(sortedCodes)" as NSString

        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: height),
            format: format
        )

        let image = renderer.image { context in
            let graphics = context.cgContext
            graphics.setFillColor(AppColors.ocean.cgColor)
            graphics.fill(CGRect(x: 0, y: 0, width: width, height: height))

            var labels: [(feature: PoliticalCountryFeature, rect: CGRect, color: UIColor)] = []

            for feature in PoliticalCountryData.shared {
                let state = fillState(
                    for: feature,
                    visitedCountryCodes: visitedCountryCodes
                )
                let fillColor = color(for: state, country: feature)
                let path = countryPath(for: feature)
                guard !path.isEmpty else {
                    continue
                }

                fillColor.setFill()
                path.usesEvenOddFillRule = true
                path.fill()

                AppColors.border.setStroke()
                path.lineWidth = 1.1
                path.stroke()

                guard let name = feature.displayName(language: language),
                      feature.labelRank <= maxRank else {
                    continue
                }

                labels.append(
                    (
                        feature: feature,
                        rect: .zero,
                        color: fillColor
                    )
                )
                _ = name
            }

            drawLabels(
                labels: labels,
                language: language,
                graphics: graphics
            )
        }

        cache.setObject(image, forKey: cacheKey)
        return image
    }

    private static func drawLabels(
        labels: [(feature: PoliticalCountryFeature, rect: CGRect, color: UIColor)],
        language: String,
        graphics: CGContext
    ) {
        var occupied: [CGRect] = []

        for item in labels.sorted(by: { $0.feature.labelRank < $1.feature.labelRank }) {
            guard let text = item.feature.displayName(language: language) else {
                continue
            }

            let fontSize = max(CGFloat(18), CGFloat(40 - item.feature.labelRank * 3))
            let textColor = contrastTextColor(for: item.color)
            let haloColor: UIColor = textColor == AppColors.lightText
                ? AppColors.darkHalo
                : AppColors.lightHalo
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .semibold),
                .foregroundColor: textColor,
                .strokeColor: haloColor,
                .strokeWidth: -4.8
            ]
            let attributed = NSAttributedString(string: text, attributes: attributes)
            let textSize = attributed.size()
            let center = mapPoint(
                longitude: item.feature.labelLongitude,
                latitude: item.feature.labelLatitude
            )
            let rect = CGRect(
                x: center.x - textSize.width / 2,
                y: center.y - textSize.height / 2,
                width: textSize.width,
                height: textSize.height
            ).insetBy(dx: -5, dy: -3)

            let wrapped = [
                rect,
                rect.offsetBy(dx: -CGFloat(width), dy: 0),
                rect.offsetBy(dx: CGFloat(width), dy: 0)
            ]

            if wrapped.contains(where: { candidate in
                occupied.contains(where: { candidate.intersects($0) })
            }) {
                continue
            }

            attributed.draw(
                in: CGRect(
                    x: center.x - textSize.width / 2,
                    y: center.y - textSize.height / 2,
                    width: textSize.width,
                    height: textSize.height
                )
            )

            occupied.append(contentsOf: wrapped.filter {
                $0.maxX > 0 && $0.minX < CGFloat(width)
            })
        }
    }

    private static func fillState(
        for feature: PoliticalCountryFeature,
        visitedCountryCodes: Set<String>
    ) -> CountryFillState {
        if feature.isChina {
            return .homeCountry
        }

        if visitedCountryCodes.contains(feature.countryCode) {
            return .visitedOtherCountry
        }

        return .unvisitedOtherCountry
    }

    private static func color(
        for state: CountryFillState,
        country feature: PoliticalCountryFeature
    ) -> UIColor {
        switch state {
        case .homeCountry:
            return AppColors.homeCountry
        case .visitedOtherCountry:
            return brightColor(
                base: continentColor(feature.continent),
                key: feature.admin
            )
        case .unvisitedOtherCountry:
            return dimColor(key: feature.admin)
        }
    }

    private static func brightColor(
        base: (CGFloat, CGFloat, CGFloat),
        key: String
    ) -> UIColor {
        let offset = CGFloat(stableHash(key) % 15 - 7) / 100
        return UIColor(
            red: clamp(base.0 + offset),
            green: clamp(base.1 + offset * 0.65),
            blue: clamp(base.2 - offset * 0.35),
            alpha: 1
        )
    }

    private static func dimColor(key: String) -> UIColor {
        let variation = CGFloat(stableHash(key) % 12) / 100
        return UIColor(
            red: 0.52 + variation,
            green: 0.54 + variation,
            blue: 0.56 + variation,
            alpha: 1
        )
    }

    private static func continentColor(
        _ continent: String
    ) -> (CGFloat, CGFloat, CGFloat) {
        switch continent {
        case "Africa":
            return (0.91, 0.65, 0.32)
        case "Antarctica":
            return (0.77, 0.84, 0.87)
        case "Asia":
            return (0.42, 0.76, 0.50)
        case "Europe":
            return (0.61, 0.53, 0.88)
        case "North America":
            return (0.89, 0.57, 0.38)
        case "Oceania":
            return (0.33, 0.75, 0.82)
        case "South America":
            return (0.38, 0.80, 0.55)
        default:
            return (0.48, 0.66, 0.70)
        }
    }

    private static func contrastTextColor(for background: UIColor) -> UIColor {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        background.getRed(&red, green: &green, blue: &blue, alpha: nil)
        let luminance = 0.2126 * linearized(red)
            + 0.7152 * linearized(green)
            + 0.0722 * linearized(blue)
        let lightContrast = (1.0 + 0.05) / (luminance + 0.05)
        let darkContrast = (luminance + 0.05) / 0.05

        return lightContrast > darkContrast
            ? AppColors.lightText
            : AppColors.darkText
    }

    private static func linearized(_ component: CGFloat) -> CGFloat {
        component <= 0.04045
            ? component / 12.92
            : pow((component + 0.055) / 1.055, 2.4)
    }

    private static func countryPath(
        for feature: PoliticalCountryFeature
    ) -> UIBezierPath {
        let path = UIBezierPath()

        for polygon in feature.polygons {
            for ring in polygon {
                guard let first = ring.first else {
                    continue
                }

                path.move(to: mapPoint(longitude: first[0], latitude: first[1]))
                var previousLongitude = first[0]

                for coordinate in ring.dropFirst() {
                    let longitude = coordinate[0]
                    if abs(longitude - previousLongitude) > 180 {
                        path.move(to: mapPoint(longitude: longitude, latitude: coordinate[1]))
                    } else {
                        path.addLine(
                            to: mapPoint(longitude: longitude, latitude: coordinate[1])
                        )
                    }
                    previousLongitude = longitude
                }
            }
        }

        return path
    }

    private static func mapPoint(
        longitude: Double,
        latitude: Double
    ) -> CGPoint {
        CGPoint(
            x: CGFloat((longitude + 180) / 360) * CGFloat(width),
            y: CGFloat((90 - latitude) / 180) * CGFloat(height)
        )
    }

    private static func stableHash(_ value: String) -> UInt32 {
        value.unicodeScalars.reduce(2_166_136_261) { result, scalar in
            (result ^ scalar.value) &* 16_777_619
        }
    }

    private static func clamp(_ value: CGFloat) -> CGFloat {
        min(max(value, 0.12), 0.96)
    }

    private enum AppColors {
        static let ocean = UIColor(
            red: 0.035,
            green: 0.145,
            blue: 0.235,
            alpha: 1
        )
        static let border = UIColor(
            red: 0.08,
            green: 0.15,
            blue: 0.20,
            alpha: 0.75
        )
        static let homeCountry = UIColor(
            red: 0.96,
            green: 0.70,
            blue: 0.20,
            alpha: 1
        )
        static let darkText = UIColor(
            red: 0.06,
            green: 0.11,
            blue: 0.15,
            alpha: 1
        )
        static let lightText = UIColor(
            red: 0.97,
            green: 0.96,
            blue: 0.91,
            alpha: 1
        )
        static let darkHalo = UIColor(
            red: 0.01,
            green: 0.03,
            blue: 0.05,
            alpha: 0.95
        )
        static let lightHalo = UIColor(
            red: 0.98,
            green: 0.96,
            blue: 0.90,
            alpha: 0.92
        )
    }
}
