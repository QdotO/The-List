//
//  The_ListApp.swift
//  The List
//
//  Created by Quincy Obeng on 12/4/25.
//

import Foundation
import SwiftData
import SwiftUI

@main
struct The_ListApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ListItem.self
        ])

        let appGroupID = "group.com.quincy.shared"

        // Attempt to store SwiftData backing store in the shared App Group container
        let sharedStoreURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("SwiftData", isDirectory: true)

        let modelConfiguration: ModelConfiguration

        if let sharedStoreURL {
            modelConfiguration = ModelConfiguration(schema: schema, url: sharedStoreURL)
        } else {
            // Fallback: use default app sandbox storage if App Group URL is unavailable
            modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        }

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
