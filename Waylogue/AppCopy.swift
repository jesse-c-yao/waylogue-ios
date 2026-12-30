import Foundation

struct AppCopy {
    struct Waylogue: Decodable {
        struct Brand: Decodable {
            let english: String
            let chinese: String
        }

        struct Splash: Decodable {
            let loading: String
        }

        struct Home: Decodable {
            let earth: String
            let journey: String
            let journeyEmpty: String
            let zoom: String

            enum CodingKeys: String, CodingKey {
                case earth
                case journey
                case journeyEmpty = "journey-empty"
                case zoom
            }
        }

        let brand: Brand
        let splash: Splash
        let home: Home
    }

    struct Root: Decodable {
        let waylogue: Waylogue
    }

    let waylogue: Waylogue
}

enum AppCopyProvider {
    // Temporarily pinned to Chinese. Restore locale detection when English copy is ready:
    // Locale.preferredLanguages.first?.hasPrefix("zh") == true ? "zh" : "en"
    static let currentLanguageCode = "zh"

    static let current: AppCopy = {
        let resourceName = currentLanguageCode == "zh" ? "zh-CN" : "en-US"

        for subdirectory in ["Content", nil] {
            guard let url = Bundle.main.url(
                forResource: resourceName,
                withExtension: "json",
                subdirectory: subdirectory
            ) else {
                continue
            }

            do {
                let data = try Data(contentsOf: url)
                let root = try JSONDecoder().decode(AppCopy.Root.self, from: data)
                return AppCopy(waylogue: root.waylogue)
            } catch {
                assertionFailure("Unable to load \(resourceName): \(error)")
            }
        }

        return AppCopy(
            waylogue: .init(
                brand: .init(english: "WAYLOGUE", chinese: "漫游集"),
                splash: .init(loading: "Opening your atlas..."),
                home: .init(
                    earth: "Earth",
                    journey: "Journey",
                    journeyEmpty: "Your journeys will gather here.",
                    zoom: "Size"
                )
            )
        )
    }()
}
