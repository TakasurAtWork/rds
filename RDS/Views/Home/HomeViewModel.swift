//
//  HomeViewModel.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation
import CoreLocation

@MainActor
public class HomeViewModel: ObservableObject {
    @Published var events: [Event] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    // MARK: - Dependencies
    
    private let eventSearchRepository: EventSearchRepository
    private let eventManagementRepository: EventManagementRepository
    
    // MARK: - Initialization
    
    init(
        eventSearchRepository: EventSearchRepository,
        eventManagementRepository: EventManagementRepository
    ) {
        self.eventSearchRepository = eventSearchRepository
        self.eventManagementRepository = eventManagementRepository
    }
    
    // MARK: - Public Methods
    
    func loadEvents() async {
        isLoading = true
        errorMessage = nil
        
        do {
            events = try await eventManagementRepository.getAllEvents()
        } catch {
            errorMessage = "Failed to load events: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func createEvent(name: String, location: String, date: Date, latitude: Double, longitude: Double) async -> Bool {
        let newEvent = Event(
            id: UUID().uuidString,
            name: name,
            location: location,
            date: date,
            latitude: latitude,
            longitude: longitude
        )
        
        do {
            let createdEvent = try await eventManagementRepository.createEvent(newEvent)
            events.append(createdEvent)
            return true
        } catch {
            errorMessage = "Failed to create event: \(error.localizedDescription)"
            return false
        }
    }
    
    func searchNearby(location: CLLocationCoordinate2D) async {
        isLoading = true
        errorMessage = nil
        
        do {
            events = try await eventSearchRepository.findEvents(near: location)
        } catch {
            errorMessage = "Failed to search events: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
}