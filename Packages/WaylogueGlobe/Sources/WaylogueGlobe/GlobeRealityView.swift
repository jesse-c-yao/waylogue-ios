import QuartzCore
import RealityKit
import SwiftUI
import UIKit

struct GlobeRealityView: UIViewRepresentable {
    let markers: [GlobeMarker]
    let languageCode: String
    let homeCountryCode: String
    let initialLongitude: Double
    let highlightedCountryCodes: Set<String>
    @Binding var zoomPercent: Double
    let onCountrySelect: (GlobeCountry) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            zoomPercent: $zoomPercent,
            languageCode: languageCode,
            homeCountryCode: homeCountryCode,
            initialLongitude: initialLongitude,
            onCountrySelect: onCountrySelect
        )
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(
            frame: .zero,
            cameraMode: .nonAR,
            automaticallyConfigureSession: false
        )
        arView.renderOptions.insert(.disableGroundingShadows)
        arView.isOpaque = false
        arView.backgroundColor = .clear
        arView.layer.isOpaque = false
        arView.environment.background = .color(.clear)

        let globeAnchor = AnchorEntity()
        let globe = ModelEntity(
            mesh: GlobeMesh.make(),
            materials: [Coordinator.fallbackMaterial()]
        )
        globe.name = "globe"
        globe.components.set(
            CollisionComponent(shapes: [.generateSphere(radius: 1)])
        )
        globeAnchor.addChild(globe)

        let markerContainer = Entity()
        markerContainer.name = "markers"
        globe.addChild(markerContainer)

        arView.scene.addAnchor(globeAnchor)
        context.coordinator.globe = globe
        context.coordinator.markerContainer = markerContainer
        context.coordinator.update(
            zoomPercent: zoomPercent,
            markers: markers,
            languageCode: languageCode,
            homeCountryCode: homeCountryCode,
            highlightedCountryCodes: highlightedCountryCodes
        )

        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 48
        let cameraAnchor = AnchorEntity(world: [0, 0, 3.2])
        cameraAnchor.addChild(camera)
        arView.scene.addAnchor(cameraAnchor)

        let light = DirectionalLight()
        light.light.intensity = 25_000
        let lightAnchor = AnchorEntity(world: [1.8, 2.5, 3])
        lightAnchor.addChild(light)
        arView.scene.addAnchor(lightAnchor)

        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        pan.maximumNumberOfTouches = 1
        arView.addGestureRecognizer(pan)

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tap.numberOfTapsRequired = 1
        tap.require(toFail: pan)
        arView.addGestureRecognizer(tap)

        let pinch = UIPinchGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePinch(_:))
        )
        arView.addGestureRecognizer(pinch)

        return arView
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.stopRotationInertia()
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.zoomPercent = $zoomPercent
        context.coordinator.onCountrySelect = onCountrySelect
        context.coordinator.update(
            zoomPercent: zoomPercent,
            markers: markers,
            languageCode: languageCode,
            homeCountryCode: homeCountryCode,
            highlightedCountryCodes: highlightedCountryCodes
        )
    }

    @MainActor
    final class Coordinator: NSObject {
        var globe: ModelEntity?
        var markerContainer: Entity?
        var zoomPercent: Binding<Double>
        var onCountrySelect: (GlobeCountry) -> Void

        private var yaw: Float
        private var pitch: Float = 0
        private var pinchStartZoom = 100.0
        private var requestedTextureKey = ""
        private var textureRequestID = UUID()
        private var languageCode: String
        private var homeCountryCode: String
        private var highlightedCountryCodes: Set<String> = []
        private var rotationVelocity = CGPoint.zero
        private var inertiaLink: CADisplayLink?
        private var isSelectingCountry = false
        private let selectionFeedback = UIImpactFeedbackGenerator(style: .light)

        init(
            zoomPercent: Binding<Double>,
            languageCode: String,
            homeCountryCode: String,
            initialLongitude: Double,
            onCountrySelect: @escaping (GlobeCountry) -> Void
        ) {
            self.zoomPercent = zoomPercent
            self.languageCode = languageCode
            self.homeCountryCode = homeCountryCode
            self.yaw = -Float(initialLongitude * .pi / 180)
            self.onCountrySelect = onCountrySelect
        }

        @objc
        func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard globe != nil else { return }

            if gesture.state == .began {
                stopRotationInertia()
            }

            let translation = gesture.translation(in: gesture.view)
            yaw += Float(translation.x) * 0.008
            pitch += Float(translation.y) * 0.008
            applyOrientation()
            gesture.setTranslation(.zero, in: gesture.view)

            if gesture.state == .ended || gesture.state == .cancelled {
                startRotationInertia(velocity: gesture.velocity(in: gesture.view))
            }
        }

        @objc
        func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let arView = gesture.view as? ARView,
                  let globe,
                  let hit = arView.hitTest(
                      gesture.location(in: arView),
                      query: .nearest
                  ).first else {
                return
            }

            let localPoint = globe.convert(position: hit.position, from: nil)
            let direction = simd_normalize(localPoint)
            let latitude = asin(min(max(Double(direction.y), -1), 1))
                * 180 / Double.pi
            let longitude = atan2(
                Double(direction.x),
                Double(direction.z)
            ) * 180 / Double.pi

            guard !isSelectingCountry,
                  let country = CountryAtlas.country(
                      latitude: latitude,
                      longitude: longitude
                  ) else {
                return
            }

            isSelectingCountry = true
            selectionFeedback.prepare()
            selectionFeedback.impactOccurred(intensity: 0.72)

            let restingScale = Float(zoomPercent.wrappedValue / 100)
            globe.scale = SIMD3(repeating: restingScale * 1.012)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
                guard let self else { return }
                applyZoom(zoomPercent.wrappedValue)
                onCountrySelect(country)

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    self.isSelectingCountry = false
                }
            }
        }

        @objc
        func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began {
                stopRotationInertia()
                pinchStartZoom = zoomPercent.wrappedValue
            }

            let proposedZoom = pinchStartZoom * Double(gesture.scale)
            let clampedZoom = min(max(proposedZoom, 50), 200)
            zoomPercent.wrappedValue = clampedZoom
            applyZoom(clampedZoom)
        }

        func update(
            zoomPercent: Double,
            markers: [GlobeMarker],
            languageCode: String,
            homeCountryCode: String,
            highlightedCountryCodes: Set<String>
        ) {
            self.languageCode = languageCode
            self.homeCountryCode = homeCountryCode
            self.highlightedCountryCodes = highlightedCountryCodes
            applyOrientation()
            applyZoom(zoomPercent)
            requestTexture(for: zoomPercent)
            rebuildMarkers(markers)
        }

        private func applyOrientation() {
            let yawRotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
            let pitchRotation = simd_quatf(angle: pitch, axis: [1, 0, 0])
            globe?.orientation = simd_mul(pitchRotation, yawRotation)
        }

        private func applyZoom(_ percent: Double) {
            let scale = Float(percent / 100)
            globe?.scale = SIMD3(repeating: scale)
        }

        private func requestTexture(for zoomPercent: Double) {
            let visibility = labelVisibility(for: zoomPercent)
            let language = languageCode
            let highlighted = highlightedCountryCodes.sorted().joined(separator: ",")
            let majorStep = Int((visibility.major * 10).rounded())
            let detailStep = Int((visibility.detail * 10).rounded())
            let key = "\(language)-\(homeCountryCode)-\(visibility.rank)-\(majorStep)-\(detailStep)-\(highlighted)"

            guard key != requestedTextureKey else {
                return
            }

            requestedTextureKey = key
            let requestID = UUID()
            textureRequestID = requestID
            let highlightedCopy = highlightedCountryCodes
            let homeCountryCopy = homeCountryCode

            Task {
                let image = await Task.detached(priority: .userInitiated) {
                    PoliticalGlobeRenderer.render(
                        language: language,
                        homeCountryCode: homeCountryCopy,
                        highlightedCountryCodes: highlightedCopy,
                        maxRank: visibility.rank,
                        majorLabelOpacity: visibility.major,
                        detailLabelOpacity: visibility.detail
                    )
                }.value

                guard requestID == textureRequestID,
                      let image,
                      let cgImage = image.cgImage,
                      let texture = try? await TextureResource(
                        image: cgImage,
                        withName: key,
                        options: .init(semantic: nil)
                      ) else {
                    return
                }

                var material = UnlitMaterial()
                material.color = .init(
                    tint: UIColor.white,
                    texture: MaterialParameters.Texture(texture)
                )
                globe?.model?.materials = [material]
            }
        }

        private func labelVisibility(
            for zoomPercent: Double
        ) -> (rank: Int, major: CGFloat, detail: CGFloat) {
            let major: CGFloat
            let detail: CGFloat

            if zoomPercent < 70 {
                return (0, 0, 0)
            } else if zoomPercent < 80 {
                major = CGFloat((zoomPercent - 70) / 10)
                detail = 0
            } else if zoomPercent < 140 {
                major = 1
                detail = 0
            } else if zoomPercent < 155 {
                major = 1
                detail = CGFloat((zoomPercent - 140) / 15)
            } else {
                major = 1
                detail = 1
            }

            return (
                zoomPercent >= 140 ? 6 : 3,
                major,
                detail
            )
        }

        private func startRotationInertia(velocity: CGPoint) {
            let speed = hypot(velocity.x, velocity.y)
            guard speed > 120 else {
                return
            }

            rotationVelocity = CGPoint(
                x: min(max(velocity.x, -1_400), 1_400),
                y: min(max(velocity.y, -1_400), 1_400)
            )
            inertiaLink?.invalidate()
            let link = CADisplayLink(
                target: self,
                selector: #selector(stepRotationInertia(_:))
            )
            link.add(to: .main, forMode: .common)
            inertiaLink = link
        }

        @objc
        private func stepRotationInertia(_ link: CADisplayLink) {
            let deltaTime = min(
                max(link.targetTimestamp - link.timestamp, 0),
                1.0 / 30.0
            )
            yaw += Float(rotationVelocity.x * deltaTime * 0.008)
            pitch += Float(rotationVelocity.y * deltaTime * 0.008)
            applyOrientation()

            let damping = pow(0.92, deltaTime * 60)
            rotationVelocity.x *= damping
            rotationVelocity.y *= damping

            if hypot(rotationVelocity.x, rotationVelocity.y) < 18 {
                stopRotationInertia()
            }
        }

        func stopRotationInertia() {
            inertiaLink?.invalidate()
            inertiaLink = nil
            rotationVelocity = .zero
        }

        private func rebuildMarkers(_ markers: [GlobeMarker]) {
            guard let markerContainer else {
                return
            }

            markerContainer.children.removeAll()

            let markerMaterial = SimpleMaterial(
                color: UIColor(
                    red: 0.95,
                    green: 0.36,
                    blue: 0.28,
                    alpha: 1
                ),
                roughness: 0.65,
                isMetallic: false
            )
            let labelMaterial = UnlitMaterial(
                color: UIColor(
                    red: 0.96,
                    green: 0.95,
                    blue: 0.91,
                    alpha: 1
                )
            )

            for markerData in markers {
                guard markerData.latitude.isFinite,
                      markerData.longitude.isFinite else {
                    continue
                }

                let normal = simd_normalize(
                    GlobeRealityView.position(
                        latitude: Float(markerData.latitude),
                        longitude: Float(markerData.longitude),
                        radius: 1
                    )
                )

                let marker = ModelEntity(
                    mesh: .generateSphere(radius: 0.045),
                    materials: [markerMaterial]
                )
                marker.position = normal * 1.04
                marker.name = "marker-\(markerData.id)"
                markerContainer.addChild(marker)

                let label = ModelEntity(
                    mesh: .generateText(
                        markerData.label,
                        extrusionDepth: 0.001,
                        font: .systemFont(ofSize: 0.075, weight: .semibold)
                    ),
                    materials: [labelMaterial]
                )
                label.scale = SIMD3(repeating: 0.42)
                label.position = normal * 1.14
                label.orientation = simd_quatf(
                    from: [0, 0, 1],
                    to: normal
                )
                markerContainer.addChild(label)
            }
        }

        static func fallbackMaterial() -> SimpleMaterial {
            SimpleMaterial(
                color: UIColor(
                    red: 0.06,
                    green: 0.23,
                    blue: 0.35,
                    alpha: 1
                ),
                roughness: 0.86,
                isMetallic: false
            )
        }
    }

    static func position(
        latitude: Float,
        longitude: Float,
        radius: Float
    ) -> SIMD3<Float> {
        let latitudeRadians = latitude * .pi / 180
        let longitudeRadians = longitude * .pi / 180
        let latitudeCosine = cos(latitudeRadians)

        return [
            radius * latitudeCosine * sin(longitudeRadians),
            radius * sin(latitudeRadians),
            radius * latitudeCosine * cos(longitudeRadians)
        ]
    }
}
