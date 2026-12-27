import Foundation

/// A Gregorian calendar day. Unlike a timestamp it cannot shift when the device travels.
public struct JourneyDay: Codable, Comparable, Hashable, Sendable, CustomStringConvertible {
    public let description: String

    public init(_ date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        description = String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    public func date(in timeZone: TimeZone = .current) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let fields = description.split(separator: "-").compactMap { Int($0) }
        guard fields.count == 3, (1...9999).contains(fields[0]),
              (1...12).contains(fields[1]), (1...31).contains(fields[2]) else { return nil }
        return calendar.date(from: DateComponents(year: fields[0], month: fields[1], day: fields[2], hour: 12))
    }

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let text = try? value.decode(String.self) {
            description = text
            let utc = TimeZone.gmt
            guard let date = date(in: utc), JourneyDay(date, timeZone: utc).description == text else {
                throw DecodingError.dataCorruptedError(in: value, debugDescription: "Expected a valid YYYY-MM-DD day")
            }
        } else {
            // Version 1 used Foundation's default Date encoding, without the original timezone.
            description = JourneyDay(try value.decode(Date.self)).description
        }
    }

    public func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        try value.encode(description)
    }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.description < rhs.description }
}
