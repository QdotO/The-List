//
//  AgentSyncService.swift
//  The List
//

import Foundation
import SwiftData

actor AgentSyncService {
    private let settings: AgentSettings
    private let containerProvider: @Sendable () -> ModelContainer
    private var task: Task<Void, Never>?
    private let interval: UInt64 = 5_000_000_000

    init(settings: AgentSettings, containerProvider: @escaping @Sendable () -> ModelContainer) {
        self.settings = settings
        self.containerProvider = containerProvider
    }

    func start() {
        if task != nil { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func tick() async {
        let configured = await MainActor.run { settings.isConfigured && settings.enabled }
        guard configured else { return }

        let client: AgentClient
        do {
            client = try await MainActor.run { try AgentClient.make(from: settings) }
        } catch {
            return
        }

        await submitPending(client: client)
        await pullUpdates(client: client)
    }

    // MARK: - Submit pending items

    @MainActor
    private func submitPending(client: AgentClient) async {
        let context = ModelContext(containerProvider())
        let pendingDescriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.agentTaskId == nil && $0.agentStatusRaw == "none" }
        )
        let pending: [ListItem]
        do {
            pending = try context.fetch(pendingDescriptor)
        } catch {
            return
        }

        for item in pending {
            do {
                let task = try await client.submit(item)
                item.agentTaskId = task.id
                item.agentStatus = AgentStatus(rawValue: task.status) ?? .queued
                item.agentSubmittedAt = task.submittedAt ?? Date()
                item.agentUpdatedAt = task.updatedAt ?? Date()
                item.agentResult = task.result
                item.agentError = task.error
            } catch AgentClientError.transport(_) {
                // Network error: attempt WoL wake and retry once after 8 s.
                try? await client.wakeHost()
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                do {
                    let task = try await client.submit(item)
                    item.agentTaskId = task.id
                    item.agentStatus = AgentStatus(rawValue: task.status) ?? .queued
                    item.agentSubmittedAt = task.submittedAt ?? Date()
                    item.agentUpdatedAt = task.updatedAt ?? Date()
                    item.agentResult = task.result
                    item.agentError = task.error
                } catch {
                    continue
                }
            } catch {
                // Leave the item in `.none` so we retry on the next tick.
                continue
            }
        }
        try? context.save()
    }

    // MARK: - Pull updates

    @MainActor
    private func pullUpdates(client: AgentClient) async {
        let context = ModelContext(containerProvider())

        let allDescriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.agentTaskId != nil }
        )
        let local: [ListItem]
        do {
            local = try context.fetch(allDescriptor)
        } catch {
            return
        }

        let maxLocal = local.compactMap { $0.agentUpdatedAt }.max()
        let cursor = maxLocal ?? settings.lastSyncCursor

        let updates: [AgentTask]
        do {
            updates = try await client.fetchUpdates(since: cursor)
        } catch {
            return
        }

        var byId: [String: ListItem] = [:]
        for it in local { if let id = it.agentTaskId { byId[id] = it } }

        var maxUpdated = cursor
        for t in updates {
            if let item = byId[t.id] {
                item.agentStatus = AgentStatus(rawValue: t.status) ?? item.agentStatus
                if let r = t.result { item.agentResult = r }
                if let e = t.error { item.agentError = e }
                if let s = t.submittedAt { item.agentSubmittedAt = s }
                if let u = t.updatedAt { item.agentUpdatedAt = u }
            }
            if let u = t.updatedAt {
                if let m = maxUpdated { maxUpdated = max(m, u) } else { maxUpdated = u }
            }
        }

        try? context.save()
        if let maxUpdated { settings.lastSyncCursor = maxUpdated }
    }
}
