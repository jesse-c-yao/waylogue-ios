import RealityKit

enum GlobeMesh {
    static func make(radius: Float = 1) -> MeshResource {
        let longitudeSegments = 256
        let latitudeSegments = 128
        var positions: [SIMD3<Float>] = []
        var textureCoordinates: [SIMD2<Float>] = []

        positions.reserveCapacity(
            (longitudeSegments + 1) * (latitudeSegments + 1)
        )
        textureCoordinates.reserveCapacity(positions.capacity)

        for row in 0...latitudeSegments {
            let v = Float(row) / Float(latitudeSegments)
            let latitude = Float.pi / 2 - v * Float.pi
            let latitudeCosine = cos(latitude)

            for column in 0...longitudeSegments {
                let u = Float(column) / Float(longitudeSegments)
                let longitude = -Float.pi + u * 2 * Float.pi

                positions.append(
                    SIMD3(
                        radius * latitudeCosine * sin(longitude),
                        radius * sin(latitude),
                        radius * latitudeCosine * cos(longitude)
                    )
                )
                textureCoordinates.append(SIMD2(u, 1 - v))
            }
        }

        var indices: [UInt32] = []
        indices.reserveCapacity(
            longitudeSegments * latitudeSegments * 6
        )
        let rowLength = longitudeSegments + 1

        for row in 0..<latitudeSegments {
            for column in 0..<longitudeSegments {
                let topLeft = UInt32(row * rowLength + column)
                let topRight = topLeft + 1
                let bottomLeft = UInt32((row + 1) * rowLength + column)
                let bottomRight = bottomLeft + 1

                indices.append(contentsOf: [
                    topLeft, bottomLeft, topRight,
                    topRight, bottomLeft, bottomRight
                ])
            }
        }

        var descriptor = MeshDescriptor(name: "politicalGlobe")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(
            textureCoordinates
        )
        descriptor.primitives = .triangles(indices)

        return (try? MeshResource.generate(from: [descriptor]))
            ?? .generateSphere(radius: radius)
    }
}
