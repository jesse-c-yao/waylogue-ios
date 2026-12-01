import AppKit
import CoreGraphics
import Foundation
import ImageIO

guard (4...6).contains(CommandLine.arguments.count) else {
    fputs(
        "usage: add_country_labels.swift <input.geojson> <base.png> <output.png> [en|zh] [max-rank]\n",
        stderr
    )
    exit(2)
}

let geojsonURL = URL(fileURLWithPath: CommandLine.arguments[1])
let inputURL = URL(fileURLWithPath: CommandLine.arguments[2])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[3])
let language = CommandLine.arguments.count >= 5 ? CommandLine.arguments[4].lowercased() : "en"
let maxRank = CommandLine.arguments.count == 6 ? Int(CommandLine.arguments[5]) ?? 6 : 6
guard ["en", "zh"].contains(language) else {
    fatalError("Unsupported label language: \(language)")
}

let geojsonData = try Data(contentsOf: geojsonURL)
let root = try JSONSerialization.jsonObject(with: geojsonData) as! [String: Any]
let features = root["features"] as! [[String: Any]]

guard let source = CGImageSourceCreateWithURL(inputURL as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    fatalError("Unable to read base texture")
}

let width = image.width
let height = image.height
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
guard let context = CGContext(
    data: nil,
    width: width,
    height: height,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("Unable to create drawing context")
}

context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

struct Label {
    let name: String
    let longitude: Double
    let latitude: Double
    let rank: Int
}

let labels = features.compactMap { feature -> Label? in
    guard let properties = feature["properties"] as? [String: Any],
          let admin = properties["ADMIN"] as? String,
          let longitude = properties["LABEL_X"] as? Double,
          let latitude = properties["LABEL_Y"] as? Double,
          let rankNumber = properties["LABELRANK"] as? NSNumber else {
        return nil
    }

    guard admin != "Taiwan" else {
        return nil
    }

    let englishName = properties["NAME_EN"] as? String ?? admin
    let localizedName = language == "zh"
        ? properties["NAME_ZH"] as? String ?? englishName
        : englishName
    let name: String

    if admin == "China" {
        name = language == "zh" ? "中国" : "China"
    } else {
        name = localizedName
    }

    return Label(
        name: name,
        longitude: longitude,
        latitude: latitude,
        rank: rankNumber.intValue
    )
}.filter { $0.rank <= maxRank }.sorted {
    if $0.rank == $1.rank {
        return $0.name < $1.name
    }
    return $0.rank < $1.rank
}

let graphicsContext = NSGraphicsContext(
    cgContext: context,
    flipped: false
)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = graphicsContext

var occupiedRects: [CGRect] = []

for label in labels {
    let fontSize = max(CGFloat(18), CGFloat(40 - label.rank * 3))
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
        .foregroundColor: NSColor.white,
        .strokeColor: NSColor(
            calibratedRed: 0.02,
            green: 0.05,
            blue: 0.08,
            alpha: 0.95
        ),
        .strokeWidth: -3.2
    ]
    let attributed = NSAttributedString(
        string: label.name,
        attributes: attributes
    )
    let textSize = attributed.size()
    let centerX = CGFloat((label.longitude + 180) / 360) * CGFloat(width)
    let centerY = CGFloat((label.latitude + 90) / 180) * CGFloat(height)
    let rect = CGRect(
        x: centerX - textSize.width / 2,
        y: centerY - textSize.height / 2,
        width: textSize.width,
        height: textSize.height
    ).insetBy(dx: -5, dy: -3)

    let wrappedRects = [
        rect,
        rect.offsetBy(dx: -CGFloat(width), dy: 0),
        rect.offsetBy(dx: CGFloat(width), dy: 0)
    ]

    let collides = wrappedRects.contains { candidate in
        occupiedRects.contains { candidate.intersects($0) }
    }
    guard !collides else {
        continue
    }

    let drawRect = CGRect(
        x: centerX - textSize.width / 2,
        y: centerY - textSize.height / 2,
        width: textSize.width,
        height: textSize.height
    )
    attributed.draw(in: drawRect)

    for candidate in wrappedRects where candidate.maxX > 0 && candidate.minX < CGFloat(width) {
        occupiedRects.append(candidate)
    }
}

NSGraphicsContext.restoreGraphicsState()

guard let outputImage = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
        outputURL as CFURL,
        "public.png" as CFString,
        1,
        nil
      ) else {
    fatalError("Unable to create output image")
}

CGImageDestinationAddImage(destination, outputImage, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Unable to write labelled texture")
}
