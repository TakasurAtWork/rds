//
//  MapViewModel.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation

@MainActor
public class MapViewModel: ObservableObject {
    @Published var events: [Event] = []
    @Published var selectedEvent: Event?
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
}