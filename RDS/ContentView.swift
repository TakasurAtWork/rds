//
//  ContentView.swift
//  RDS
//

import SwiftUI

struct ContentView: View {

    init(viewDependencyContainer: ViewDependencyContainer) {
        _homeViewModel = State(initialValue: viewDependencyContainer.makeHomeViewModel())
        _mapViewModel = State(initialValue: viewDependencyContainer.makeMapViewModel())
        _settingsViewModel = State(initialValue: viewDependencyContainer.makeSettingsViewModel())
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(viewModel: homeViewModel)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)

            MapView(viewModel: mapViewModel)
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
                .tag(1)

            SettingsView(viewModel: settingsViewModel)
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(2)
        }
        .tint(.blue)
    }

    @State private var homeViewModel: HomeViewModel
    @State private var mapViewModel: MapViewModel
    @State private var settingsViewModel: SettingsViewModel
    @State private var selectedTab = 0
}
