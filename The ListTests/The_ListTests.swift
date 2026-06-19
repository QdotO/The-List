//
//  The_ListTests.swift
//  The ListTests
//
//  Created by Quincy Obeng on 12/4/25.
//

import Foundation
import Testing
@testable import The_List

struct The_ListTests {

    @Test func listItemKeepsStableAgentClientId() async throws {
        let item = ListItem(title: "Put the shelf together")

        let first = item.stableAgentClientId
        let second = item.stableAgentClientId

        #expect(first == second)
        #expect(item.agentClientId == first)
        #expect(!first.isEmpty)
    }

    @Test func inputParserRoutesGroceryToday() async throws {
        let fixedNow = try #require(Self.fixedDate)
        let calendar = Self.utcCalendar
        let parser = ListItemInputParser(calendar: calendar, now: { fixedNow })

        let parsed = parser.parse("Buy milk today")

        #expect(parsed.title == "Buy milk today")
        #expect(parsed.category == .grocery)
        #expect(parsed.priority == .medium)
        #expect(parsed.expirationType == .today)
        #expect(parsed.expirationDate == calendar.date(bySettingHour: 23, minute: 59, second: 59, of: fixedNow))
    }

    @Test func inputParserRoutesUrgentHouseholdSoon() async throws {
        let fixedNow = try #require(Self.fixedDate)
        let calendar = Self.utcCalendar
        let parser = ListItemInputParser(calendar: calendar, now: { fixedNow })

        let parsed = parser.parse("Fix sink urgent soon")

        #expect(parsed.category == .household)
        #expect(parsed.priority == .high)
        #expect(parsed.expirationType == .thisWeek)
        #expect(parsed.expirationDate == calendar.date(byAdding: .day, value: 7, to: fixedNow))
    }

    @Test func reopenedTerminalItemClearsAgentTaskForNewSubmission() async throws {
        let item = ListItem(title: "Reopen shelf task")
        item.agentTaskId = "old-task"
        item.agentStatus = .cancelled
        item.agentResult = "cancelled"
        item.agentError = "stale"
        item.agentSubmittedAt = Self.fixedDate
        item.agentUpdatedAt = Self.fixedDate
        item.agentMirroredAppStatusRaw = AgentAppStatus.completed.rawValue

        item.resetAgentTaskForReopen()

        #expect(item.agentTaskId == nil)
        #expect(item.agentStatus == .none)
        #expect(item.agentResult == nil)
        #expect(item.agentError == nil)
        #expect(item.agentSubmittedAt == nil)
        #expect(item.agentUpdatedAt == nil)
        #expect(item.agentMirroredAppStatusRaw == nil)
    }

    @Test func deletedItemReportsDeletedAppSyncStatus() async throws {
        let item = ListItem(title: "Delete after sync")

        item.markDeleted()

        #expect(item.isDeleted)
        #expect(item.appSyncStatus == .deleted)
    }

    @Test func completedItemReportsCompletedAppSyncStatusWithoutTask() async throws {
        let item = ListItem(title: "Already done")

        item.markComplete()

        #expect(item.agentTaskId == nil)
        #expect(item.appSyncStatus == .completed)
    }

    @Test func invalidRawValuesSurfaceValidationIssues() async throws {
        let item = ListItem(title: "Legacy row")
        item.categoryRaw = "Errand"
        item.priorityRaw = 9
        item.expirationTypeRaw = "Eventually"
        item.agentStatusRaw = "blocked"

        #expect(item.validationIssues() == [
            .invalidCategory("Errand"),
            .invalidPriority(9),
            .invalidExpirationType("Eventually"),
            .invalidAgentStatus("blocked"),
        ])

        var categoryError: ListItemValidationError?
        do {
            _ = try item.requireCategory()
        } catch let error as ListItemValidationError {
            categoryError = error
        }
        #expect(categoryError == .invalidCategory("Errand"))
    }

    @Test func appGroupStoreMigrationCopiesStoreAndSidecars() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: root) }

        let source = root.appendingPathComponent("default.store")
        let destination = root.appendingPathComponent("group").appendingPathComponent("SwiftData")
        try "main".write(to: source, atomically: true, encoding: .utf8)
        try "wal".write(to: URL(fileURLWithPath: source.path + "-wal"), atomically: true, encoding: .utf8)
        try "shm".write(to: URL(fileURLWithPath: source.path + "-shm"), atomically: true, encoding: .utf8)

        SwiftDataStoreMigrator.copyFirstExistingStoreIfNeeded(
            from: [root.appendingPathComponent("missing.store"), source],
            to: destination,
            fileManager: fileManager
        )

        #expect(try String(contentsOf: destination, encoding: .utf8) == "main")
        #expect(try String(contentsOf: URL(fileURLWithPath: destination.path + "-wal"), encoding: .utf8) == "wal")
        #expect(try String(contentsOf: URL(fileURLWithPath: destination.path + "-shm"), encoding: .utf8) == "shm")
    }

    @Test func appGroupStoreMigrationDoesNotOverwriteExistingStore() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: root) }

        let source = root.appendingPathComponent("default.store")
        let destination = root.appendingPathComponent("SwiftData")
        try "source".write(to: source, atomically: true, encoding: .utf8)
        try "destination".write(to: destination, atomically: true, encoding: .utf8)

        SwiftDataStoreMigrator.copyFirstExistingStoreIfNeeded(
            from: [source],
            to: destination,
            fileManager: fileManager
        )

        #expect(try String(contentsOf: destination, encoding: .utf8) == "destination")
    }

    private static var fixedDate: Date? {
        ISO8601DateFormatter().date(from: "2026-06-18T12:00:00Z")
    }

    private static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

}
