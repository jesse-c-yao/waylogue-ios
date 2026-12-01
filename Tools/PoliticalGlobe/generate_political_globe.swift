import AppKit
import CoreGraphics
import Foundation
import ImageIO

guard CommandLine.arguments.count == 3 else {
    fputs("usage: generate_political_globe.swift <input.geojson> <output.png>\n", stderr)
    exit(2)
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])
let data = try Data(contentsOf: inputURL)
let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
let features = root["features"] as! [[String: Any]]

let width = 4_096
let height = 2_048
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

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        colorSpace: colorSpace,
        components: [red, green, blue, alpha]
    )!
}

func continentalColor(_ continent: String) -> (CGFloat, CGFloat, CGFloat) {
    switch continent {
    case "Africa":
        return (0.72, 0.48, 0.25)
    case "Antarctica":
        return (0.66, 0.73, 0.76)
    case "Asia":
        return (0.38, 0.61, 0.42)
    case "Europe":
        return (0.49, 0.43, 0.69)
    case "North America":
        return (0.72, 0.48, 0.34)
    case "Oceania":
        return (0.27, 0.60, 0.65)
    case "South America":
        return (0.33, 0.65, 0.45)
    default:
        return (0.18, 0.35, 0.42)
    }
}

func adjustedColor(
    base: (CGFloat, CGFloat, CGFloat),
    country: String
) -> CGColor {
    let hash = country.unicodeScalars.reduce(0) { partial, scalar in
        (partial &* 31) &+ Int(scalar.value)
    }

    let offset = CGFloat((hash % 19) - 9) / 100
    let red = min(max(base.0 + offset, 0.12), 0.92)
    let green = min(max(base.1 + offset * 0.65, 0.16), 0.92)
    let blue = min(max(base.2 - offset * 0.35, 0.12), 0.92)
    return color(red, green, blue)
}

func mapPoint(_ coordinate: [Double]) -> CGPoint {
    let longitude = coordinate[0]
    let latitude = coordinate[1]
    return CGPoint(
        x: CGFloat((longitude + 180) / 360) * CGFloat(width),
        y: CGFloat((latitude + 90) / 180) * CGFloat(height)
    )
}

func addRing(_ ring: [[Double]], to path: CGMutablePath) {
    guard let first = ring.first else {
        return
    }

    path.move(to: mapPoint(first))
    var previousLongitude = first[0]

    for coordinate in ring.dropFirst() {
        let longitude = coordinate[0]
        if abs(longitude - previousLongitude) > 180 {
            path.move(to: mapPoint(coordinate))
        } else {
            path.addLine(to: mapPoint(coordinate))
        }
        previousLongitude = longitude
    }
}

func polygonRings(from geometry: [String: Any]) -> [[[[Double]]]] {
    let type = geometry["type"] as! String
    let coordinates = geometry["coordinates"] as! [Any]

    switch type {
    case "Polygon":
        return [coordinates as! [[[Double]]]]
    case "MultiPolygon":
        return coordinates as! [[[[Double]]]]
    default:
        return []
    }
}

context.setFillColor(color(0.035, 0.145, 0.235))
context.fill(CGRect(x: 0, y: 0, width: width, height: height))

for feature in features {
    guard let properties = feature["properties"] as? [String: Any],
          let geometry = feature["geometry"] as? [String: Any] else {
        continue
    }

    let continent = properties["CONTINENT"] as? String ?? ""
    if continent == "Seven seas (open ocean)" {
        continue
    }

    let sourceCountry = properties["ADMIN"] as? String ?? "Unknown"
    let country = sourceCountry == "Taiwan" ? "China" : sourceCountry
    let path = CGMutablePath()

    for polygon in polygonRings(from: geometry) {
        for ring in polygon {
            addRing(ring, to: path)
        }
    }

    guard !path.isEmpty else {
        continue
    }

    context.addPath(path)
    context.setFillColor(adjustedColor(base: continentalColor(continent), country: country))
    context.drawPath(using: .eoFill)

    context.addPath(path)
    context.setStrokeColor(color(0.025, 0.080, 0.125, 0.75))
    context.setLineWidth(1.35)
    context.strokePath()
}

guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
        outputURL as CFURL,
        "public.png" as CFString,
        1,
        nil
      ) else {
    fatalError("Unable to create PNG")
}

CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Unable to write PNG")
}
