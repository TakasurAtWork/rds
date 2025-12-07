//
//  MapView.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import SwiftUI
import MapKit

struct MapView: View {
    @StateObject private var viewModel = AppDependencyContainer.shared.viewDependencyContainer.makeMapViewModel()
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
            span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
        )
    )
    
    var body: some View {
        NavigationView {
            ZStack {
                Map(position: $position) {
                    ForEach(viewModel.events) { event in
                        Annotation(event.name, coordinate: event.coordinate) {
                            VStack {
                                Image(systemName: "mappin.circle.fill")
                                    .font(.title)
                                    .foregroundColor(.red)
                                
                                Text(event.name)
                                    .font(.caption)
                                    .padding(4)
                                    .background(Color.white)
                                    .cornerRadius(4)
                                    .shadow(radius: 2)
                            }
                            .onTapGesture {
                                viewModel.selectedEvent = event
                            }
                        }
                    }
                }
                .edgesIgnoringSafeArea(.all)
                
                // Event Detail Card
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
                
                // Loading Overlay
                if viewModel.isLoading {
                    Color.black.opacity(0.3)
                        .edgesIgnoringSafeArea(.all)
                    
                    ProgressView("Loading events...")
                        .padding()
                        .background(Color.white)
                        .cornerRadius(10)
                }
            }
            .navigationTitle("Events Map")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await viewModel.loadEvents()
            }
        }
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
                        .foregroundColor(.gray)
                        .font(.title3)
                }
            }
            
            HStack {
                Image(systemName: "location.fill")
                    .foregroundColor(.red)
                Text(event.location)
                    .font(.subheadline)
            }
            
            HStack {
                Image(systemName: "calendar")
                    .foregroundColor(.blue)
                Text(event.date, style: .date)
                    .font(.subheadline)
            }
            
            HStack {
                Image(systemName: "clock")
                    .foregroundColor(.blue)
                Text(event.date, style: .time)
                    .font(.subheadline)
            }
            
            Divider()
            
            HStack {
                Text("Coordinates:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(event.latitude, specifier: "%.4f"), \(event.longitude, specifier: "%.4f")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(radius: 10)
    }
}

#Preview {
    MapView()
}