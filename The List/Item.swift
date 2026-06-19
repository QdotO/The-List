//
//  Item.swift
//  The List
//
//  Created by Quincy Obeng on 12/4/25.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - Category Enum
enum ListCategory: String, Codable, CaseIterable {
    case shopping = "Shopping"
    case todo = "To-Do"
    case note = "Note"
    case reminder = "Reminder"
    case household = "Household"
    case grocery = "Grocery"

    var icon: String {
        switch self {
        case .shopping: return "cart.fill"
        case .todo: return "checkmark.circle.fill"
        case .note: return "note.text"
        case .reminder: return "bell.fill"
        case .household: return "house.fill"
        case .grocery: return "leaf.fill"
        }
    }

    var color: Color {
        switch self {
        case .shopping: return .purple
        case .todo: return .blue
        case .note: return .orange
        case .reminder: return .red
        case .household: return .teal
        case .grocery: return .green
        }
    }

    // Curated Deck palette - bold, less default, with clearer value rhythm.
    var brutalistColor: Color {
        switch self {
        case .shopping: return Color(red: 0.192, green: 0.341, blue: 0.847)  // Cobalt
        case .todo: return Color(red: 0.071, green: 0.075, blue: 0.094)  // Ink
        case .note: return Color(red: 0.788, green: 0.580, blue: 0.180)  // Ochre paper
        case .reminder: return Color(red: 0.788, green: 0.271, blue: 0.404)  // Berry
        case .household: return Color(red: 0.145, green: 0.427, blue: 0.482)  // Petrol
        case .grocery: return Color(red: 0.271, green: 0.722, blue: 0.420)  // Basil
        }
    }
}

// MARK: - Priority Enum
enum ListPriority: Int, Codable, CaseIterable {
    case low = 0
    case medium = 1
    case high = 2

    var label: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }
}

// MARK: - Expiration Type
enum ExpirationType: String, Codable, CaseIterable {
    case none = "None"
    case today = "Today"
    case thisWeek = "This Week"
    case custom = "Custom"
}

// MARK: - Agent Status
enum AgentStatus: String, Codable, CaseIterable {
    case none
    case queued
    case running
    case done
    case failed
    case cancelled

    var label: String {
        switch self {
        case .none: return "Not Submitted"
        case .queued: return "Queued"
        case .running: return "Running"
        case .done: return "Done"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        }
    }

    var icon: String {
        switch self {
        case .none: return "circle.dashed"
        case .queued: return "clock"
        case .running: return "gearshape.2.fill"
        case .done: return "checkmark.seal.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .cancelled: return "slash.circle"
        }
    }
}

enum AgentAppStatus: String, Codable {
    case active
    case completed
    case deleted
}

enum ListItemValidationError: Error, Equatable, LocalizedError {
    case invalidCategory(String)
    case invalidPriority(Int)
    case invalidExpirationType(String)
    case invalidAgentStatus(String)

    var errorDescription: String? {
        switch self {
        case .invalidCategory(let raw): return "Invalid category: \(raw)"
        case .invalidPriority(let raw): return "Invalid priority: \(raw)"
        case .invalidExpirationType(let raw): return "Invalid expiration type: \(raw)"
        case .invalidAgentStatus(let raw): return "Invalid agent status: \(raw)"
        }
    }
}

// MARK: - ListItem Model
@Model
final class ListItem {
    var title: String
    var notes: String
    var categoryRaw: String
    var priorityRaw: Int
    var expirationTypeRaw: String
    var expirationDate: Date?
    var isCompleted: Bool
    var createdAt: Date
    var completedAt: Date?
    var deletedAt: Date?

    // Agent integration fields (added with lightweight migration; all optional/defaulted)
    var agentClientId: String?
    var agentTaskId: String?
    var agentStatusRaw: String = AgentStatus.none.rawValue
    var agentResult: String?
    var agentError: String?
    var agentSubmittedAt: Date?
    var agentUpdatedAt: Date?
    var agentMirroredAppStatusRaw: String?

    var category: ListCategory {
        get { ListCategory(rawValue: categoryRaw) ?? .todo }
        set { categoryRaw = newValue.rawValue }
    }

    var priority: ListPriority {
        get { ListPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    var expirationType: ExpirationType {
        get { ExpirationType(rawValue: expirationTypeRaw) ?? .none }
        set { expirationTypeRaw = newValue.rawValue }
    }

    var agentStatus: AgentStatus {
        get { AgentStatus(rawValue: agentStatusRaw) ?? .none }
        set { agentStatusRaw = newValue.rawValue }
    }

    var isDeleted: Bool {
        deletedAt != nil
    }

    var appSyncStatus: AgentAppStatus {
        if isDeleted { return .deleted }
        return isCompleted ? .completed : .active
    }

    var stableAgentClientId: String {
        if let agentClientId, !agentClientId.isEmpty {
            return agentClientId
        }
        let newId = UUID().uuidString
        agentClientId = newId
        return newId
    }

    @discardableResult
    func ensureStableAgentClientId() -> String {
        stableAgentClientId
    }

    func resetAgentTaskForReopen() {
        agentTaskId = nil
        agentStatus = .none
        agentResult = nil
        agentError = nil
        agentSubmittedAt = nil
        agentUpdatedAt = nil
        agentMirroredAppStatusRaw = nil
    }

    var isExpired: Bool {
        guard let expirationDate = expirationDate else { return false }
        return Date() > expirationDate
    }

    var isExpiringToday: Bool {
        guard let expirationDate = expirationDate else { return false }
        return Calendar.current.isDateInToday(expirationDate)
    }

    var isExpiringThisWeek: Bool {
        guard let expirationDate = expirationDate,
            let weekFromNow = Calendar.current.date(byAdding: .day, value: 7, to: Date())
        else {
            return false
        }
        let now = Date()
        return expirationDate > now && expirationDate <= weekFromNow
    }

    init(
        title: String,
        notes: String = "",
        category: ListCategory = .todo,
        priority: ListPriority = .medium,
        expirationType: ExpirationType = .none,
        expirationDate: Date? = nil
    ) {
        self.title = title
        self.notes = notes
        self.categoryRaw = category.rawValue
        self.priorityRaw = priority.rawValue
        self.expirationTypeRaw = expirationType.rawValue
        self.expirationDate = expirationDate
        self.isCompleted = false
        self.createdAt = Date()
        self.completedAt = nil
        self.deletedAt = nil
        self.agentClientId = UUID().uuidString
        self.agentTaskId = nil
        self.agentStatusRaw = AgentStatus.none.rawValue
        self.agentResult = nil
        self.agentError = nil
        self.agentSubmittedAt = nil
        self.agentUpdatedAt = nil
        self.agentMirroredAppStatusRaw = nil
    }

    func markComplete() {
        isCompleted = true
        completedAt = Date()
    }

    func markIncomplete() {
        isCompleted = false
        completedAt = nil
    }

    func markDeleted() {
        deletedAt = deletedAt ?? Date()
    }

    func requireCategory() throws -> ListCategory {
        guard let category = ListCategory(rawValue: categoryRaw) else {
            throw ListItemValidationError.invalidCategory(categoryRaw)
        }
        return category
    }

    func requirePriority() throws -> ListPriority {
        guard let priority = ListPriority(rawValue: priorityRaw) else {
            throw ListItemValidationError.invalidPriority(priorityRaw)
        }
        return priority
    }

    func requireExpirationType() throws -> ExpirationType {
        guard let expirationType = ExpirationType(rawValue: expirationTypeRaw) else {
            throw ListItemValidationError.invalidExpirationType(expirationTypeRaw)
        }
        return expirationType
    }

    func requireAgentStatus() throws -> AgentStatus {
        guard let agentStatus = AgentStatus(rawValue: agentStatusRaw) else {
            throw ListItemValidationError.invalidAgentStatus(agentStatusRaw)
        }
        return agentStatus
    }

    func validationIssues() -> [ListItemValidationError] {
        var issues: [ListItemValidationError] = []
        if ListCategory(rawValue: categoryRaw) == nil {
            issues.append(.invalidCategory(categoryRaw))
        }
        if ListPriority(rawValue: priorityRaw) == nil {
            issues.append(.invalidPriority(priorityRaw))
        }
        if ExpirationType(rawValue: expirationTypeRaw) == nil {
            issues.append(.invalidExpirationType(expirationTypeRaw))
        }
        if AgentStatus(rawValue: agentStatusRaw) == nil {
            issues.append(.invalidAgentStatus(agentStatusRaw))
        }
        return issues
    }
}
