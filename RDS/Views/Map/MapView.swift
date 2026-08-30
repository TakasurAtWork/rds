//
//  MapView.swift
//  RDS
//

import SwiftUI
import MapKit

struct MapView: View {

    let viewModel: MapViewModel

    var body: some View {
        NavigationStack {
            ZStack {
                map

                if let errorMessage = viewModel.errorMessage {
                    VStack {
                        ErrorBanner(message: errorMessage)
                        Spacer()
                    }
                }

                if let selectedEvent = viewModel.selectedEvent {
                    VStack {
                        Spacer()
                        EventDetailCard(event: selectedEvent) {
                            viewModel.selectedEvent = nil
                        }
                        .padding()
                        .transition(.move(edge: .bottom))
                    }
                }

                if viewModel.isLoading {
                    ProgressView("Finding events near you...")
                        .padding()
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .navigationTitle("Events Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Nearby") {
                        Task { await viewModel.findNearbyEvents() }
                    }
                    .disabled(viewModel.isLoading)
                }
            }
            .task {
                await viewModel.start()
            }
        }
    }

    private var map: some View {
        Map(position: $position) {
            ForEach(viewModel.events) { event in
                Annotation(event.name, coordinate: event.coordinate) {
                    EventPin(event: event, tint: .red) {
                        viewModel.selectedEvent = event
                    }
                }
            }

            ForEach(viewModel.nearbyEvents) { event in
                Annotation(event.name, coordinate: event.coordinate) {
                    EventPin(event: event, tint: .blue) {
                        viewModel.selectedEvent = event
                    }
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }

    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
            span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
        )
    )
}

struct EventPin: View {
    let event: Event
    let tint: Color
    let onTap: () -> Void

    var body: some View {
        VStack {
            Image(systemName: "mappin.circle.fill")
                .font(.title)
                .foregroundStyle(tint)

            Text(event.name)
                .font(.caption)
                .padding(4)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .shadow(radius: 2)
        }
        .onTapGesture(perform: onTap)
    }
}

struct EventDetailCard: View {
    let event: Event
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(event.name)
                    .font(.headline)

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
                .accessibilityLabel("Close")
            }

            Label(event.location, systemImage: "location.fill")
                .font(.subheadline)

            Label {
                Text(event.date, style: .date)
            } icon: {
                Image(systemName: "calendar")
            }
            .font(.subheadline)

            Label {
                Text(event.date, style: .time)
            } icon: {
                Image(systemName: "clock")
            }
            .font(.subheadline)

            Divider()

            LabeledContent("Coordinates") {
                Text("\(event.latitude, specifier: "%.4f"), \(event.longitude, specifier: "%.4f")")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 10)
    }
}
