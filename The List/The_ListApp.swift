//
//  The_ListApp.swift
//  The List
//
//  Created by Quincy Obeng on 12/4/25.
//

import Foundation
import SwiftData
import SwiftUI
import UIKit

@main
struct The_ListApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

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

    @StateObject private var agentSettings = AgentSettings()
    @State private var syncService: AgentSyncService?
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(agentSettings)
                .task {
                    AppDelegate.settings = agentSettings
                    if syncService == nil {
                        let container = sharedModelContainer
                        let svc = AgentSyncService(settings: agentSettings) { container }
                        syncService = svc
                        AppDelegate.syncService = svc
                        await svc.start()
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    guard let svc = syncService else { return }
                    Task {
                        if phase == .active {
                            await svc.start()
                        } else {
                            await svc.stop()
                        }
                    }
                }
                .onAppear { UIApplication.shared.registerForRemoteNotifications() }
        }
        .modelContainer(sharedModelContainer)
    }
}
