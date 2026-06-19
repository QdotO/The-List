//
//  AgentSyncService.swift
//  The List
//

import Foundation
import SwiftData

private struct AgentUpdateCursor {
    let updatedAt: Date
    let taskId: String

    func isAfter(_ other: AgentUpdateCursor?) -> Bool {
        guard let other else { return true }
        if updatedAt != other.updatedAt { return updatedAt > other.updatedAt }
        return taskId > other.taskId
    }
}

actor AgentSyncService {
    private let settings: AgentSettings
    private let containerProvider: @Sendable () -> ModelContainer
    private var task: Task<Void, Never>?
    private let interval: UInt64 = 5_000_000_000
    private let syncFetchLimit = 200

    init(settings: AgentSettings, containerProvider: @escaping @Sendable () -> ModelContainer) {
        self.settings = settings
        self.containerProvider = containerProvider
    }

    func start() {
        if task != nil { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(nanoseconds: self?.interval ?? 5_000_000_000)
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

        await prepareReopenedTerminalItems()
        await submitPending(client: client)
        await pushAppState(client: client)
        await pullUpdates(client: client)
    }

    // MARK: - Local state preparation

    @MainActor
    private func prepareReopenedTerminalItems() async {
        let context = ModelContext(containerProvider())
        var descriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.agentTaskId != nil && $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.agentUpdatedAt, order: .forward)]
        )
        descriptor.fetchLimit = syncFetchLimit
        let items: [ListItem]
        do {
            items = try context.fetch(descriptor)
        } catch {
            return
        }

        var changed = false
        for item in items where item.appSyncStatus == .active {
            if item.agentStatus == .done || item.agentStatus == .cancelled {
                item.resetAgentTaskForReopen()
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    // MARK: - Submit pending items

    @MainActor
    private func submitPending(client: AgentClient) async {
        let context = ModelContext(containerProvider())
        var pendingDescriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate {
                $0.agentTaskId == nil
                    && $0.agentStatusRaw == "none"
                    && !$0.isCompleted
                    && $0.deletedAt == nil
            },
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        pendingDescriptor.fetchLimit = syncFetchLimit
        let pending: [ListItem]
        do {
            pending = try context.fetch(pendingDescriptor)
        } catch {
            return
        }

        for item in pending {
            item.ensureStableAgentClientId()
            try? context.save()

            do {
                let task = try await client.submit(item)
                try apply(
                    task,
                    to: item,
                    fallbackSubmittedAt: Date(),
                    fallbackUpdatedAt: Date(),
                    updateMirroredAppStatus: true
                )
            } catch AgentClientError.transport(_) {
                // Network error: attempt WoL wake and retry once after 8 s.
                try? await client.wakeHost()
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                do {
                    let task = try await client.submit(item)
                    try apply(
                        task,
                        to: item,
                        fallbackSubmittedAt: Date(),
                        fallbackUpdatedAt: Date(),
                        updateMirroredAppStatus: true
                    )
                } catch {
                    continue
                }
            } catch AgentClientError.invalidItem(let message) {
                item.agentStatus = .failed
                item.agentError = message
                item.agentUpdatedAt = Date()
            } catch {
                // Leave the item in `.none` so we retry on the next tick.
                continue
            }
        }
        try? context.save()
    }

    // MARK: - Push app-facing state

    private nonisolated func appStatus(for item: ListItem) -> String {
        item.appSyncStatus.rawValue
    }

    @MainActor
    private func pushAppState(client: AgentClient) async {
        let context = ModelContext(containerProvider())
        var descriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.agentTaskId != nil },
            sortBy: [SortDescriptor(\.agentUpdatedAt, order: .forward)]
        )
        descriptor.fetchLimit = syncFetchLimit
        let items: [ListItem]
        do {
            items = try context.fetch(descriptor)
        } catch {
            return
        }

        for item in items {
            guard let taskId = item.agentTaskId else { continue }
            let desired = appStatus(for: item)
            if item.agentMirroredAppStatusRaw == desired { continue }
            do {
                let task = try await client.updateAppStatus(taskId: taskId, appStatus: desired)
                try apply(task, to: item)
                item.agentMirroredAppStatusRaw = desired
                if desired == AgentAppStatus.deleted.rawValue {
                    context.delete(item)
                }
            } catch {
                if desired == AgentAppStatus.deleted.rawValue,
                   case AgentClientError.http(let status, _) = error,
                   status == 404 {
                    context.delete(item)
                }
                continue
            }
        }

        try? context.save()
    }

    // MARK: - Pull updates

    @MainActor
    private func pullUpdates(client: AgentClient) async {
        let context = ModelContext(containerProvider())

        var allDescriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.agentTaskId != nil },
            sortBy: [SortDescriptor(\.agentUpdatedAt, order: .forward)]
        )
        allDescriptor.fetchLimit = syncFetchLimit
        let local: [ListItem]
        do {
            local = try context.fetch(allDescriptor)
        } catch {
            return
        }

        let localCursor = local.compactMap { item -> AgentUpdateCursor? in
            guard let updatedAt = item.agentUpdatedAt, let taskId = item.agentTaskId else { return nil }
            return AgentUpdateCursor(updatedAt: updatedAt, taskId: taskId)
        }.reduce(nil as AgentUpdateCursor?) { best, cursor in
            cursor.isAfter(best) ? cursor : best
        }
        let savedCursor = settings.lastSyncCursor.map {
            AgentUpdateCursor(updatedAt: $0, taskId: settings.lastSyncCursorId ?? "")
        }
        let cursor = [localCursor, savedCursor].compactMap { $0 }.reduce(nil as AgentUpdateCursor?) { best, cursor in
            cursor.isAfter(best) ? cursor : best
        }

        let updates: [AgentTask]
        do {
            let sinceId = cursor?.taskId.isEmpty == false ? cursor?.taskId : nil
            updates = try await client.fetchUpdates(since: cursor?.updatedAt, sinceId: sinceId)
        } catch {
            return
        }

        var byId: [String: ListItem] = [:]
        for it in local { if let id = it.agentTaskId { byId[id] = it } }

        var maxUpdated = cursor
        for t in updates {
            if let item = byId[t.id] {
                try? apply(t, to: item)
            }
            if let u = t.updatedAt {
                let next = AgentUpdateCursor(updatedAt: u, taskId: t.id)
                if next.isAfter(maxUpdated) { maxUpdated = next }
            }
        }

        try? context.save()
        if let maxUpdated {
            settings.lastSyncCursor = maxUpdated.updatedAt
            settings.lastSyncCursorId = maxUpdated.taskId
        }
    }

    @MainActor
    private func apply(
        _ task: AgentTask,
        to item: ListItem,
        fallbackSubmittedAt: Date? = nil,
        fallbackUpdatedAt: Date? = nil,
        updateMirroredAppStatus: Bool = false
    ) throws {
        let status = try AgentStatus.validated(server: task.status)
        item.agentTaskId = task.id
        item.agentStatus = status
        item.agentSubmittedAt = task.submittedAt ?? fallbackSubmittedAt ?? item.agentSubmittedAt
        item.agentUpdatedAt = task.updatedAt ?? fallbackUpdatedAt ?? item.agentUpdatedAt
        item.agentResult = task.result
        item.agentError = task.error
        if updateMirroredAppStatus {
            item.agentMirroredAppStatusRaw = appStatus(for: item)
        }
    }
}
