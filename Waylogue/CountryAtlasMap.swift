import MapLibre
import SwiftUI
import UIKit

struct CountryAtlasMap: UIViewRepresentable {
    let countryCode: String
    let fallbackCenter: CLLocationCoordinate2D
    let cities: [AtlasCity]
    let visitedIDs: Set<String>
    let homeCityID: String?
    let onCityTap: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MLNMapView {
        let style = ##"{"version":8,"sources":{},"layers":[{"id":"background","type":"background","paint":{"background-color":"#E6EFF2"}}]}"##
        let map = AtlasMapView(frame: .zero, styleJSON: style)
        let coordinator = context.coordinator
        coordinator.countryCode = countryCode
        coordinator.cities = cities
        coordinator.visitedIDs = visitedIDs
        coordinator.homeCityID = homeCityID
        coordinator.onCityTap = onCityTap
        map.delegate = coordinator
        map.setCenter(fallbackCenter, zoomLevel: 3, animated: false)
        map.minimumZoomLevel = 1
        map.maximumZoomLevel = 10
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.logoView.isHidden = true
        map.attributionButton.isHidden = true
        map.onLayout = { [weak coordinator, weak map] in
            guard let map else { return }
            coordinator?.fitIfNeeded(map)
        }
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:)))
        tap.cancelsTouchesInView = false
        map.addGestureRecognizer(tap)
        // Assign after setting the delegate because local styles can load synchronously.
        map.styleJSON = style
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onCityTap = onCityTap
        let appearanceChanged = coordinator.visitedIDs != visitedIDs || coordinator.homeCityID != homeCityID
        if coordinator.cities != cities || appearanceChanged {
            coordinator.homeCityID = homeCityID
            coordinator.cities = cities
            coordinator.visitedIDs = visitedIDs
            if appearanceChanged { coordinator.invalidateLabels() }
            coordinator.refreshLabels(on: map)
        }
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var countryCode = ""
        var cities: [AtlasCity] = []
        var homeCityID: String?
        var visitedIDs: Set<String> = []
        var onCityTap: ((String) -> Void)?
        private var annotations: [CityAnnotation] = []
        private var hitAreas: [(String, CGRect)] = []
        private var displayedIDs: [String] = []
        private var bounds: MLNCoordinateBounds?
        private var styleReady = false
        private var didFit = false
        private var initialZoom: Double?
        private var showingNames = false
        private var lastRefresh = Date.distantPast

        func invalidateLabels() { displayedIDs = ["__refresh__"] }

        func mapView(_ map: MLNMapView, didFinishLoading style: MLNStyle) {
            if let url = GlobalAtlas.geometryURL(for: countryCode),
               let data = try? Data(contentsOf: url),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                let source = MLNShapeSource(identifier: "boundaries", shape: shape, options: nil)
                style.addSource(source)
                let land = MLNFillStyleLayer(identifier: "land", source: source)
                land.predicate = NSPredicate(format: "kind == %@", "country")
                land.fillColor = NSExpression(forConstantValue: UIColor(red: 0.85, green: 0.89, blue: 0.86, alpha: 1))
                style.addLayer(land)
                let regions = MLNLineStyleLayer(identifier: "regions", source: source)
                regions.predicate = NSPredicate(format: "kind == %@", "region")
                regions.lineColor = NSExpression(forConstantValue: UIColor(red: 0.50, green: 0.59, blue: 0.57, alpha: 1))
                regions.lineWidth = NSExpression(forConstantValue: 0.9)
                style.addLayer(regions)
                let outline = MLNLineStyleLayer(identifier: "outline", source: source)
                outline.predicate = NSPredicate(format: "kind == %@", "country")
                outline.lineColor = NSExpression(forConstantValue: UIColor(red: 0.27, green: 0.39, blue: 0.39, alpha: 1))
                outline.lineWidth = NSExpression(forConstantValue: 1.5)
                style.addLayer(outline)
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let box = json["bbox"] as? [Double], box.count == 4 {
                    bounds = MLNCoordinateBounds(
                        sw: CLLocationCoordinate2D(latitude: box[1], longitude: box[0]),
                        ne: CLLocationCoordinate2D(latitude: box[3], longitude: box[2])
                    )
                }
            }
            styleReady = true
            fitIfNeeded(map)
            refreshLabels(on: map)
        }

        func fitIfNeeded(_ map: MLNMapView) {
            guard styleReady, !didFit, map.bounds.width > 0, map.bounds.height > 0 else { return }
            didFit = true
            if let bounds {
                map.setVisibleCoordinateBounds(bounds, edgePadding: UIEdgeInsets(top: 35, left: 20, bottom: 35, right: 20), animated: false, completionHandler: nil)
            } else if cities.count == 1, let city = cities.first {
                map.setCenter(city.coordinate, zoomLevel: 7, animated: false)
            } else if !cities.isEmpty {
                let sw = CLLocationCoordinate2D(latitude: cities.map(\.lat).min()!, longitude: cities.map(\.lon).min()!)
                let ne = CLLocationCoordinate2D(latitude: cities.map(\.lat).max()!, longitude: cities.map(\.lon).max()!)
                map.setVisibleCoordinateBounds(MLNCoordinateBounds(sw: sw, ne: ne),
                    edgePadding: UIEdgeInsets(top: 35, left: 20, bottom: 35, right: 20), animated: false, completionHandler: nil)
            }
            initialZoom = map.zoomLevel
            refreshLabels(on: map)
        }

        func mapView(_ map: MLNMapView, regionDidChangeAnimated animated: Bool) {
            refreshLabels(on: map)
        }

        func mapViewRegionIsChanging(_ map: MLNMapView) {
            let now = Date()
            guard styleReady, now.timeIntervalSince(lastRefresh) >= 0.25 else { return }
            lastRefresh = now
            refreshLabels(on: map)
        }

        func refreshLabels(on map: MLNMapView) {
            guard map.bounds.width > 0, map.bounds.height > 0 else { return }
            let threshold = min((initialZoom ?? map.zoomLevel) + 1.2, 9.5)
            let namesVisible = map.zoomLevel >= threshold
            if showingNames != namesVisible {
                showingNames = namesVisible
                invalidateLabels()
            }
            let candidates = cities.sorted {
                if ($0.id == homeCityID) != ($1.id == homeCityID) { return $0.id == homeCityID }
                let a = visitedIDs.contains($0.id), b = visitedIDs.contains($1.id)
                if a != b { return a }
                if $0.rank != $1.rank { return $0.rank > $1.rank }
                return $0.id < $1.id
            }
            var occupied: [CGRect] = []
            var visible: [AtlasCity] = []
            var hits: [(String, CGRect)] = []
            for city in candidates {
                let point = map.convert(city.coordinate, toPointTo: map)
                guard map.bounds.insetBy(dx: 12, dy: 12).contains(point) else { continue }
                let showName = namesVisible || visitedIDs.contains(city.id)
                let size = (city.displayName as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold)])
                let width = showName ? size.width + 24 : 20
                let rect = CGRect(x: point.x - width / 2, y: point.y - 11, width: width, height: 22)
                guard map.bounds.contains(rect),
                      !occupied.contains(where: { $0.intersects(rect.insetBy(dx: -4, dy: -3)) }) else { continue }
                occupied.append(rect)
                visible.append(city)
                hits.append((city.id, rect.insetBy(dx: -4, dy: -4)))
            }
            hitAreas = hits
            let ids = visible.map(\.id)
            guard ids != displayedIDs else { return }
            map.removeAnnotations(annotations)
            displayedIDs = ids
            annotations = visible.map { city in
                let annotation = CityAnnotation()
                annotation.city = city
                annotation.visited = visitedIDs.contains(city.id)
                annotation.showName = namesVisible || annotation.visited
                annotation.coordinate = city.coordinate
                annotation.title = city.displayName
                return annotation
            }
            map.addAnnotations(annotations)
        }

        func mapView(_ map: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
            guard let city = annotation as? CityAnnotation, let name = city.title else { return nil }
            let view = CityLabelView(reuseIdentifier: nil)
            view.configure(name: city.showName ? name : nil, visited: city.visited, isHome: city.city?.id == homeCityID)
            return view
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let map = gesture.view else { return }
            let point = gesture.location(in: map)
            if let hit = hitAreas.first(where: { $0.1.contains(point) }), visitedIDs.contains(hit.0) {
                onCityTap?(hit.0)
            }
        }
    }
}

private final class AtlasMapView: MLNMapView {
    var onLayout: (() -> Void)?
    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }
}

private final class CityAnnotation: MLNPointAnnotation {
    var city: AtlasCity?
    var visited = false
    var showName = false
}

private final class CityLabelView: MLNAnnotationView {
    func configure(name: String?, visited: Bool, isHome: Bool) {
        let font = UIFont.systemFont(ofSize: 11, weight: .semibold)
        let label = UILabel()
        label.font = font
        label.text = name
        label.textColor = visited ? UIColor(red: 0.08, green: 0.36, blue: 0.30, alpha: 1) : .darkGray
        label.sizeToFit()
        let icon = UIImageView(image: UIImage(systemName: visited ? "flag.fill" : "circle.fill"))
        icon.tintColor = visited ? UIColor(isHome ? AppTheme.homeFlag : AppTheme.journeyFlag) : .systemGray3
        icon.contentMode = .scaleAspectFit
        let height = max(20, label.bounds.height + 4)
        let width = name == nil ? 20 : label.bounds.width + 21
        frame = CGRect(x: 0, y: 0, width: width, height: height)
        backgroundColor = UIColor.white.withAlphaComponent(0.88)
        layer.cornerRadius = 5
        icon.frame = CGRect(x: name == nil ? 5 : 4, y: (height - 11) / 2, width: 11, height: 11)
        label.frame = CGRect(x: 18, y: 2, width: label.bounds.width, height: height - 4)
        addSubview(icon)
        if name != nil { addSubview(label) }
        isEnabled = false
    }
}
