import RealityKit
import SwiftUI
import UIKit
import WaylogueData

struct EarthView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack {
            GlobeRealityView(journeys: model.journeys)
                .ignoresSafeArea(edges: .bottom)

            if model.journeys.isEmpty {
                VStack {
                    Spacer()
                    Text(AppCopyProvider.current.waylogue.home.journeyEmpty)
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

    func makeCoordinator() -> Coordinator {
        Coordinator()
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
            materials: [
                SimpleMaterial(
                    color: UIColor(
                        red: 0.06,
                        green: 0.23,
                        blue: 0.35,
                        alpha: 1
                    ),
                    roughness: 0.78,
                    isMetallic: true
                )
            ]
        )
        globe.name = "globe"
        globeAnchor.addChild(globe)

        let landMaterial = SimpleMaterial(
            color: UIColor(
                red: 0.31,
                green: 0.57,
                blue: 0.42,
                alpha: 1
            ),
            roughness: 0.92,
            isMetallic: false
        )

        for (latitude, longitude) in Self.landMasses {
            let marker = ModelEntity(
                mesh: .generateSphere(radius: 0.075),
                materials: [landMaterial]
            )
            marker.position = Self.position(
                latitude: latitude,
                longitude: longitude,
                radius: 1.01
            )
            globe.addChild(marker)
        }

        let markerContainer = Entity()
        markerContainer.name = "journeyMarkers"
        globe.addChild(markerContainer)

        arView.scene.addAnchor(globeAnchor)
        context.coordinator.globe = globe
        context.coordinator.markerContainer = markerContainer
        context.coordinator.rebuildJourneyMarkers(journeys)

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
        arView.addGestureRecognizer(pan)

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.rebuildJourneyMarkers(journeys)
    }

    final class Coordinator: NSObject {
        var globe: Entity?
        var markerContainer: Entity?

        @objc
        func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let globe else { return }
            let translation = gesture.translation(in: gesture.view)
            globe.orientation = simd_mul(
                simd_quatf(
                    angle: Float(translation.x) * 0.008,
                    axis: [0, 1, 0]
                ),
                globe.orientation
            )
            gesture.setTranslation(.zero, in: gesture.view)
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
    }

    private static let landMasses: [(Float, Float)] = [
        (45, -100),
        (38, -75),
        (-12, -55),
        (10, 20),
        (50, 20),
        (25, 80),
        (-22, 135),
        (36, 138)
    ]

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
