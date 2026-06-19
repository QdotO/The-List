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

        let fileManager = FileManager.default

        // Store SwiftData backing store in the shared App Group container.
        let sharedStoreURL = fileManager
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("SwiftData", isDirectory: true)

        let modelConfiguration: ModelConfiguration

        if let sharedStoreURL {
            SwiftDataStoreMigrator.copyFirstExistingStoreIfNeeded(
                from: SwiftDataStoreMigrator.defaultStoreCandidates(fileManager: fileManager),
                to: sharedStoreURL,
                fileManager: fileManager
            )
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
                .background(NotificationRegistrationGate())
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
        }
        .modelContainer(sharedModelContainer)
    }
}

private struct NotificationRegistrationGate: View {
    @Query(sort: \ListItem.createdAt, order: .forward) private var items: [ListItem]

    private var hasMeaningfulSavedItem: Bool {
        items.contains { item in
            !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !item.isDeleted
        }
    }

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear(perform: requestIfReady)
            .onChange(of: hasMeaningfulSavedItem) { _, _ in requestIfReady() }
    }

    private func requestIfReady() {
        guard hasMeaningfulSavedItem else { return }
        AppDelegate.requestNotificationsAfterFirstValue()
    }
}

enum SwiftDataStoreMigrator {
    static func defaultStoreCandidates(fileManager: FileManager = .default) -> [URL] {
        guard let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return []
        }

        return [
            applicationSupport.appendingPathComponent("default.store"),
            applicationSupport.appendingPathComponent("The List.store"),
            applicationSupport.appendingPathComponent("The_List.store"),
            applicationSupport.appendingPathComponent("SwiftData"),
        ]
    }

    static func copyFirstExistingStoreIfNeeded(
        from candidates: [URL],
        to destination: URL,
        fileManager: FileManager = .default
    ) {
        guard !storeExists(at: destination, fileManager: fileManager) else { return }
        guard let source = candidates.first(where: { storeExists(at: $0, fileManager: fileManager) }) else { return }

        do {
            let parent = destination.deletingLastPathComponent()
            try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)

            for (sourceURL, destinationURL) in storeFilePairs(from: source, to: destination) {
                guard fileManager.fileExists(atPath: sourceURL.path),
                      !fileManager.fileExists(atPath: destinationURL.path)
                else {
                    continue
                }
                try fileManager.copyItem(at: sourceURL, to: destinationURL)
            }
        } catch {
            print("[SwiftData] App Group store migration skipped: \(error)")
        }
    }

    static func storeExists(at url: URL, fileManager: FileManager = .default) -> Bool {
        storeFileURLs(for: url).contains { fileManager.fileExists(atPath: $0.path) }
    }

    static func storeFilePairs(from source: URL, to destination: URL) -> [(URL, URL)] {
        zip(storeFileURLs(for: source), storeFileURLs(for: destination)).map { ($0, $1) }
    }

    private static func storeFileURLs(for url: URL) -> [URL] {
        [
            url,
            URL(fileURLWithPath: url.path + "-wal"),
            URL(fileURLWithPath: url.path + "-shm"),
        ]
    }
}
