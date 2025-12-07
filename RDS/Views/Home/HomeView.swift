//
//  HomeView.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import SwiftUI
import CoreLocation

struct HomeView: View {
    @StateObject private var viewModel = AppDependencyContainer.shared.viewDependencyContainer.makeHomeViewModel()
    @State private var showingAddEvent = false
    @State private var searchText = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Search Bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    TextField("Search events...", text: $searchText)
                        .textFieldStyle(PlainTextFieldStyle())
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(10)
                .padding()
                
                // Events Feed
                if viewModel.isLoading {
                    Spacer()
                    ProgressView("Loading events...")
                    Spacer()
                } else if viewModel.events.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        Text("No events yet")
                            .font(.title2)
                            .fontWeight(.semibold)
                        Text("Create your first event to get started")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredEvents) { event in
                                EventCard(event: event)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Events Feed")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingAddEvent = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                }
            }
            .sheet(isPresented: $showingAddEvent) {
                AddEventView(viewModel: viewModel)
            }
            .task {
                await viewModel.loadEvents()
            }
        }
    }
    
    private var filteredEvents: [Event] {
        if searchText.isEmpty {
            return viewModel.events
        }
        return viewModel.events.filter { event in
            event.name.localizedCaseInsensitiveContains(searchText) ||
            event.location.localizedCaseInsensitiveContains(searchText)
        }
    }
}

struct EventCard: View {
    let event: Event
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.name)
                        .font(.headline)
                    
                    HStack {
                        Image(systemName: "location.fill")
                            .font(.caption)
                        Text(event.location)
                            .font(.subheadline)
                    }
                    .foregroundColor(.secondary)
                    
                    HStack {
                        Image(systemName: "calendar")
                            .font(.caption)
                        Text(event.date, style: .date)
                            .font(.subheadline)
                    }
                    .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 5, x: 0, y: 2)
    }
}

#Preview {
    HomeView()
}