import RealityKit
import SwiftUI
import UIKit
import WaylogueData

struct EarthView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel
    @State private var zoomPercent = 100.0

    private var visitedCountryCodes: Set<String> {
        Set(model.journeys.compactMap(\.countryCode))
    }

    var body: some View {
        ZStack(alignment: .top) {
            GlobeRealityView(
                journeys: model.journeys,
                visitedCountryCodes: visitedCountryCodes,
                zoomPercent: $zoomPercent
            )
            .ignoresSafeArea(edges: .bottom)

            HStack(spacing: 12) {
                Text(copy.home.zoom)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                Slider(
                    value: $zoomPercent,
                    in: 50...200,
                    step: 5
                )
                .tint(AppTheme.accent)
                .accessibilityLabel(copy.home.zoom)
                .accessibilityValue("\(Int(zoomPercent))%")

                Text("\(Int(zoomPercent))%")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                    .frame(width: 46, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .padding(.horizontal, 16)
            .padding(.top, 8)

            if model.journeys.isEmpty {
                VStack {
                    Spacer()
                    Text(copy.home.journeyEmpty)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 26)
                }
                .allowsHitTesting(false)
            }
        }
        .background(AppTheme.background)
    }
}

private struct GlobeRealityView: UIViewRepresentable {
    let journeys: [Journey]
    let visitedCountryCodes: Set<String>
    @Binding var zoomPercent: Double

    func makeCoordinator() -> Coordinator {
        Coordinator(zoomPercent: $zoomPercent)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(
            frame: .zero,
            cameraMode: .nonAR,
            automaticallyConfigureSession: false
        )
        arView.renderOptions.insert(.disableGroundingShadows)
        arView.environment.background = .color(
            UIColor(
                red: 0.04,
                green: 0.06,
                blue: 0.09,
                alpha: 1
            )
        )

        let globeAnchor = AnchorEntity()
        let globe = ModelEntity(
            mesh: .generateSphere(radius: 1),
            materials: [Coordinator.fallbackMaterial()]
        )
        globe.name = "globe"
        globeAnchor.addChild(globe)

        let markerContainer = Entity()
        markerContainer.name = "journeyMarkers"
        globe.addChild(markerContainer)

        arView.scene.addAnchor(globeAnchor)
        context.coordinator.globe = globe
        context.coordinator.markerContainer = markerContainer
        context.coordinator.update(
            zoomPercent: zoomPercent,
            journeys: journeys,
            visitedCountryCodes: visitedCountryCodes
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

        let pinch = UIPinchGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePinch(_:))
        )
        arView.addGestureRecognizer(pinch)

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.zoomPercent = $zoomPercent
        context.coordinator.update(
            zoomPercent: zoomPercent,
            journeys: journeys,
            visitedCountryCodes: visitedCountryCodes
        )
    }

    @MainActor
    final class Coordinator: NSObject {
        var globe: ModelEntity?
        var markerContainer: Entity?
        var zoomPercent: Binding<Double>

        private var yaw: Float = 0
        private var pitch: Float = 0
        private var pinchStartZoom = 100.0
        private var requestedTextureKey = ""
        private var textureRequestID = UUID()
        private var visitedCountryCodes: Set<String> = []

        init(zoomPercent: Binding<Double>) {
            self.zoomPercent = zoomPercent
        }

        @objc
        func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let globe else { return }
            let translation = gesture.translation(in: gesture.view)

            yaw += Float(translation.x) * 0.008
            pitch += Float(translation.y) * 0.008

            let yawRotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
            let pitchRotation = simd_quatf(angle: pitch, axis: [1, 0, 0])
            globe.orientation = simd_mul(pitchRotation, yawRotation)

            gesture.setTranslation(.zero, in: gesture.view)
        }

        @objc
        func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began {
                pinchStartZoom = zoomPercent.wrappedValue
            }

            let proposedZoom = pinchStartZoom * Double(gesture.scale)
            let clampedZoom = min(max(proposedZoom, 50), 200)
            zoomPercent.wrappedValue = clampedZoom
            applyZoom(clampedZoom)
        }

        func update(
            zoomPercent: Double,
            journeys: [Journey],
            visitedCountryCodes: Set<String>
        ) {
            self.visitedCountryCodes = visitedCountryCodes
            applyZoom(zoomPercent)
            requestTexture(for: zoomPercent)
            rebuildJourneyMarkers(journeys)
        }

        private func applyZoom(_ percent: Double) {
            let scale = Float(percent / 100)
            globe?.scale = SIMD3(repeating: scale)
        }

        private func requestTexture(for zoomPercent: Double) {
            let maxRank = labelRank(for: zoomPercent)
            let language = AppCopyProvider.currentLanguageCode
            let visited = visitedCountryCodes.sorted().joined(separator: ",")
            let key = "\(language)-\(maxRank)-\(visited)"

            guard key != requestedTextureKey else {
                return
            }

            requestedTextureKey = key
            let requestID = UUID()
            textureRequestID = requestID
            let visitedCopy = visitedCountryCodes

            Task {
                let image = await Task.detached(priority: .userInitiated) {
                    PoliticalGlobeRenderer.render(
                        language: language,
                        visitedCountryCodes: visitedCopy,
                        maxRank: maxRank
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

        private func labelRank(for zoomPercent: Double) -> Int {
            if zoomPercent < 75 {
                return 0
            }
            return zoomPercent >= 150 ? 6 : 3
        }

        func rebuildJourneyMarkers(_ journeys: [Journey]) {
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

            for journey in journeys {
                guard let latitude = journey.latitude,
                      let longitude = journey.longitude else {
                    continue
                }

                let normal = simd_normalize(
                    GlobeRealityView.position(
                        latitude: Float(latitude),
                        longitude: Float(longitude),
                        radius: 1
                    )
                )

                let marker = ModelEntity(
                    mesh: .generateSphere(radius: 0.045),
                    materials: [markerMaterial]
                )
                marker.position = normal * 1.04
                marker.name = "journey-\(journey.id.uuidString)"
                markerContainer.addChild(marker)

                let label = ModelEntity(
                    mesh: .generateText(
                        journey.destination,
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
