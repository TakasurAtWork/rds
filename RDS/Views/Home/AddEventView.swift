//
//  AddEventView.swift
//  RDS
//

import SwiftUI

struct AddEventView: View {

    let viewModel: HomeViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Event Details") {
                    TextField("Event Name", text: $eventName)
                    TextField("Location", text: $location)
                    DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                }

                Section("Coordinates") {
                    LabeledContent("Latitude") {
                        TextField("37.7749", value: $latitude, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                    }

                    LabeledContent("Longitude") {
                        TextField("-122.4194", value: $longitude, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Section {
                    Button(action: createEvent) {
                        HStack {
                            Spacer()
                            if isCreating {
                                ProgressView()
                                Text("Creating...")
                                    .padding(.leading, 8)
                            } else {
                                Text("Create Event")
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(isCreating || !isFormValid)
                }
            }
            .navigationTitle("Add Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var isFormValid: Bool {
        !eventName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func createEvent() {
        isCreating = true

        Task {
            let created = await viewModel.createEvent(
                name: eventName,
                location: location,
                date: date,
                latitude: latitude,
                longitude: longitude
            )

            isCreating = false

            if created {
                dismiss()
            }
        }
    }

    @Environment(\.dismiss) private var dismiss

    @State private var eventName = ""
    @State private var location = ""
    @State private var date = Date()
    @State private var latitude = 37.7749
    @State private var longitude = -122.4194
    @State private var isCreating = false
}
