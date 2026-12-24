import MapKit
import SwiftUI
import WaylogueGeography

struct LocationPickerView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var latitude: Double?
    @Binding var longitude: Double?
    @Binding var countryCode: String?

    @State private var position: MapCameraPosition

    init(
        latitude: Binding<Double?>,
        longitude: Binding<Double?>,
        countryCode: Binding<String?>
    ) {
        _latitude = latitude
        _longitude = longitude
        _countryCode = countryCode

        let region: MKCoordinateRegion
        if let latitude = latitude.wrappedValue,
           let longitude = longitude.wrappedValue {
            region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: latitude,
                    longitude: longitude
                ),
                span: MKCoordinateSpan(
                    latitudeDelta: 4,
                    longitudeDelta: 4
                )
            )
        } else {
            region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: 18,
                    longitude: 10
                ),
                span: MKCoordinateSpan(
                    latitudeDelta: 110,
                    longitudeDelta: 220
                )
            )
        }

        _position = State(initialValue: .region(region))
    }

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                ZStack(alignment: .top) {
                    Map(position: $position) {
                        if let coordinate {
                            Marker("Journey", coordinate: coordinate)
                                .tint(AppTheme.accent)
                        }
                    }
                    .mapStyle(.standard(elevation: .realistic))
                    .onTapGesture { point in
                        guard let coordinate = proxy.convert(point, from: .local) else {
                            return
                        }

                        latitude = coordinate.latitude
                        longitude = coordinate.longitude
                        countryCode = CountryAtlas.countryCode(
                            latitude: coordinate.latitude,
                            longitude: coordinate.longitude
                        )
                        position = .region(
                            MKCoordinateRegion(
                                center: coordinate,
                                span: MKCoordinateSpan(
                                    latitudeDelta: 4,
                                    longitudeDelta: 4
                                )
                            )
                        )
                    }

                    Text("Tap the map to choose a journey location")
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.top, 12)
                }
            }
            .navigationTitle("Journey Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else {
            return nil
        }

        return CLLocationCoordinate2D(
            latitude: latitude,
            longitude: longitude
        )
    }
}
