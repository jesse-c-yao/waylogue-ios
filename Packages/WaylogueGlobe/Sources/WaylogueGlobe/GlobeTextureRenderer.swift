import UIKit

enum PoliticalGlobeRenderer {
    private enum CountryFillState {
        case homeCountry
        case highlightedOtherCountry
        case unhighlightedOtherCountry
    }

    private static let width = 3_072
    private static let height = 1_536
    private static let cache = NSCache<NSString, UIImage>()

    static func render(
        language: String,
        homeCountryCode: String,
        highlightedCountryCodes: Set<String>,
        maxRank: Int,
        majorLabelOpacity: CGFloat,
        detailLabelOpacity: CGFloat
    ) -> UIImage? {
        let sortedCodes = highlightedCountryCodes.sorted().joined(separator: ",")
        let majorStep = Int((majorLabelOpacity * 10).rounded())
        let detailStep = Int((detailLabelOpacity * 10).rounded())
        let cacheKey = "\(language)-\(homeCountryCode)-\(maxRank)-\(majorStep)-\(detailStep)-\(sortedCodes)" as NSString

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

            var labels: [(feature: PoliticalCountryFeature, color: UIColor)] = []

            for feature in CountryAtlas.shared {
                let state = fillState(
                    for: feature,
                    homeCountryCode: homeCountryCode,
                    highlightedCountryCodes: highlightedCountryCodes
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
                path.lineWidth = 1.15
                path.stroke()

                guard feature.displayName(language: language) != nil,
                      feature.labelRank <= maxRank else {
                    continue
                }

                labels.append((feature: feature, color: fillColor))
            }

            drawLabels(
                labels: labels,
                language: language,
                majorOpacity: majorLabelOpacity,
                detailOpacity: detailLabelOpacity
            )
        }

        cache.setObject(image, forKey: cacheKey)
        return image
    }

    private static func drawLabels(
        labels: [(feature: PoliticalCountryFeature, color: UIColor)],
        language: String,
        majorOpacity: CGFloat,
        detailOpacity: CGFloat
    ) {
        var occupied: [CGRect] = []

        for item in labels.sorted(by: { $0.feature.labelRank < $1.feature.labelRank }) {
            guard let text = item.feature.displayName(language: language) else {
                continue
            }

            let opacity = item.feature.labelRank <= 3
                ? majorOpacity
                : detailOpacity
            guard opacity > 0.01 else {
                continue
            }

            let displayText = language == "zh" ? text : text.uppercased()
            let fontSize = max(
                CGFloat(18),
                CGFloat(36.0 - Double(item.feature.labelRank) * 2.5)
            )
            let textColor = contrastTextColor(for: item.color)
                .withAlphaComponent(opacity)
            let font = UIFont.systemFont(ofSize: fontSize, weight: .medium)
            var attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: textColor,
                .kern: language == "zh" ? 0.4 : 1.1
            ]

            if textColor == AppColors.lightText {
                let shadow = NSShadow()
                shadow.shadowColor = UIColor.black
                    .withAlphaComponent(0.48 * opacity)
                shadow.shadowBlurRadius = 2.2
                shadow.shadowOffset = CGSize(width: 0, height: 1)
                attributes[.shadow] = shadow
            }

            let attributed = NSAttributedString(
                string: displayText,
                attributes: attributes
            )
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
            ).insetBy(dx: -3, dy: -2)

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
        homeCountryCode: String,
        highlightedCountryCodes: Set<String>
    ) -> CountryFillState {
        if feature.countryCode == homeCountryCode {
            return .homeCountry
        }

        if highlightedCountryCodes.contains(feature.countryCode) {
            return .highlightedOtherCountry
        }

        return .unhighlightedOtherCountry
    }

    private static func color(
        for state: CountryFillState,
        country feature: PoliticalCountryFeature
    ) -> UIColor {
        switch state {
        case .homeCountry:
            return AppColors.homeCountry
        case .highlightedOtherCountry:
            return visitedColor()
        case .unhighlightedOtherCountry:
            return dimColor()
        }
    }

    private static func visitedColor() -> UIColor {
        // Country fills encode journey status, not vegetation or climate.
        return UIColor(
            red: 0.22,
            green: 0.70,
            blue: 0.59,
            alpha: 1
        )
    }

    private static func dimColor() -> UIColor {
        return UIColor(
            red: 0.75,
            green: 0.82,
            blue: 0.77,
            alpha: 1
        )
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

    private enum AppColors {
        static let ocean = UIColor(
            red: 0.035,
            green: 0.16,
            blue: 0.25,
            alpha: 1
        )
        static let border = UIColor(
            red: 0.16,
            green: 0.30,
            blue: 0.34,
            alpha: 0.94
        )
        static let homeCountry = UIColor(
            red: 0.96,
            green: 0.68,
            blue: 0.31,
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
    }
}
