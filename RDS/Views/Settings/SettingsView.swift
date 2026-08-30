//
//  SettingsView.swift
//  RDS
//

import SwiftUI

struct SettingsView: View {

    let viewModel: SettingsViewModel

    var body: some View {
        NavigationStack {
            List {
                Section {
                    userRow
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section("Account") {
                    if viewModel.isSignedIn {
                        Button {
                            Task { await viewModel.signOut() }
                        } label: {
                            Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                                .foregroundStyle(.red)
                        }
                        .disabled(viewModel.isBusy)
                    } else {
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                        SecureField("Password", text: $password)

                        Button {
                            Task { await viewModel.signIn(username: username, password: password) }
                        } label: {
                            Label("Sign in", systemImage: "person.badge.key")
                        }
                        .disabled(viewModel.isBusy)
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0.0")
                    LabeledContent("Architecture", value: "RDS Pattern")
                }

                Section("RDS Architecture") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Repository-Datastore-Service")
                            .font(.headline)

                        Text("This app demonstrates the RDS architectural pattern with:")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading, spacing: 4) {
                            Label("Repository: coordination and business rules", systemImage: "square.stack.3d.up")
                            Label("Datastore: the single source of state", systemImage: "internaldrive")
                            Label("Service: the world outside the app", systemImage: "network")
                            Label("Provider: how frameworks feed each other", systemImage: "point.3.connected.trianglepath.dotted")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Settings")
            .task {
                await viewModel.start()
            }
        }
    }

    /// Shows the signed-in user, rather than the hard-coded "John Doe" the
    /// previous version displayed no matter who was signed in.
    private var userRow: some View {
        HStack {
            Image(systemName: viewModel.isSignedIn ? "person.circle.fill" : "person.circle")
                .font(.system(size: 50))
                .foregroundStyle(.blue)

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.session?.username ?? "Guest")
                    .font(.headline)
                Text(viewModel.isSignedIn ? "Signed in" : "Not signed in")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 8)
        }
        .padding(.vertical, 8)
    }

    @State private var username = ""
    @State private var password = ""
}
