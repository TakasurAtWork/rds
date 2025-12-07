//
//  SettingsView.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel = AppDependencyContainer.shared.viewDependencyContainer.makeSettingsViewModel()
    
    var body: some View {
        NavigationView {
            List {
                // User Section
                Section {
                    HStack {
                        Image(systemName: viewModel.isLoggedIn ? "person.circle.fill" : "person.circle")
                            .font(.system(size: 50))
                            .foregroundColor(.blue)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(viewModel.isLoggedIn ? "John Doe" : "Guest User")
                                .font(.headline)
                            Text(viewModel.isLoggedIn ? "john.doe@example.com" : "Not logged in")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.leading, 8)
                    }
                    .padding(.vertical, 8)
                }
                
                // Account Section
                Section(header: Text("Account")) {
                    if viewModel.isLoggedIn {
                        Button(action: {
                            Task {
                                await viewModel.logout()
                            }
                        }) {
                            HStack {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                                Text("Logout")
                            }
                            .foregroundColor(.red)
                        }
                    } else {
                        Button(action: {
                            Task {
                                await viewModel.login(username: "demo", password: "password")
                            }
                        }) {
                            HStack {
                                Image(systemName: "person.badge.key")
                                Text("Login")
                            }
                        }
                    }
                }
                
                // App Info Section
                Section(header: Text("About")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Architecture")
                        Spacer()
                        Text("RDS Pattern")
                            .foregroundColor(.secondary)
                    }
                }
                
                // Architecture Info Section
                Section(header: Text("RDS Architecture")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Repository-Datastore-Service")
                            .font(.headline)
                        
                        Text("This app demonstrates the RDS architectural pattern with:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Repository: Business logic layer", systemImage: "square.stack.3d.up")
                            Label("Datastore: Caching & persistence", systemImage: "internaldrive")
                            Label("Service: External data sources", systemImage: "network")
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView()
}