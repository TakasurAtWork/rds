//
//  RDSApp.swift
//  RDS
//

import SwiftUI

@main
struct RDSApp: App {

    /// The single root container, built once here and passed down.
    ///
    /// This is where the application decides everything the frameworks left
    /// open: where logs go, what the clock is, where the API key comes from.
    /// Nothing below this line reaches for a global to find any of it.
    init() {
        let logProvider = OSLogLoggingProvider(category: "rds")
        let dateProvider = SystemDateProvider()

        let appDependencyContainer = AppDependencyContainer(
            logProvider: logProvider,
            dateProvider: dateProvider,
            eventSearchAPIKeyProvider: DevelopmentEventSearchAPIKeyProvider(),
            keychainService: Self.keychainService
        )

        _viewDependencyContainer = State(
            initialValue: ViewDependencyContainer(appDependencyContainer: appDependencyContainer)
        )
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewDependencyContainer: viewDependencyContainer)
        }
    }

    private static let keychainService = "com.rds.session"

    @State private var viewDependencyContainer: ViewDependencyContainer
}
