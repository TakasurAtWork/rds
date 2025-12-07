//
//  AddEventView.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import SwiftUI
import CoreLocation

struct AddEventView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: HomeViewModel
    
    @State private var eventName = ""
    @State private var location = ""
    @State private var date = Date()
    @State private var latitude = 37.7749
    @State private var longitude = -122.4194
    @State private var isCreating = false
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Event Details")) {
                    TextField("Event Name", text: $eventName)
                    TextField("Location", text: $location)
                    DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                }
                
                Section(header: Text("Coordinates")) {
                    HStack {
                        Text("Latitude")
                        Spacer()
                        TextField("37.7749", value: $latitude, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    HStack {
                        Text("Longitude")
                        Spacer()
                        TextField("-122.4194", value: $longitude, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                
                Section {
                    Button(action: createEvent) {
                        if isCreating {
                            HStack {
                                Spacer()
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle())
                                Text("Creating...")
                                    .padding(.leading, 8)
                                Spacer()
                            }
                        } else {
                            HStack {
                                Spacer()
                                Text("Create Event")
                                    .fontWeight(.semibold)
                                Spacer()
                            }
                        }
                    }
                    .disabled(isCreating || !isFormValid)
                }
            }
            .navigationTitle("Add Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var isFormValid: Bool {
        !eventName.isEmpty && !location.isEmpty
    }
    
    private func createEvent() {
        isCreating = true
        
        Task {
            let success = await viewModel.createEvent(
                name: eventName,
                location: location,
                date: date,
                latitude: latitude,
                longitude: longitude
            )
            
            isCreating = false
            
            if success {
                dismiss()
            }
        }
    }
}

#Preview {
    AddEventView(viewModel: AppDependencyContainer.shared.viewDependencyContainer.makeHomeViewModel())
}