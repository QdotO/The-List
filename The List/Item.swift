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

    // Brutalist design colors - more muted, sophisticated palette
    var brutalistColor: Color {
        switch self {
        case .shopping: return Color(red: 0.38, green: 0.22, blue: 0.85)  // Purple
        case .todo: return Color(red: 0.08, green: 0.08, blue: 0.1)  // Deep charcoal
        case .note: return Color(red: 0.85, green: 0.55, blue: 0.15)  // Amber
        case .reminder: return Color(red: 0.92, green: 0.28, blue: 0.28)  // Red
        case .household: return Color(red: 0.15, green: 0.55, blue: 0.55)  // Teal
        case .grocery: return Color(red: 0.18, green: 0.72, blue: 0.45)  // Green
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

    // Agent integration fields (added with lightweight migration; all optional/defaulted)
    var agentTaskId: String?
    var agentStatusRaw: String = AgentStatus.none.rawValue
    var agentResult: String?
    var agentError: String?
    var agentSubmittedAt: Date?
    var agentUpdatedAt: Date?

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
        self.agentTaskId = nil
        self.agentStatusRaw = AgentStatus.none.rawValue
        self.agentResult = nil
        self.agentError = nil
        self.agentSubmittedAt = nil
        self.agentUpdatedAt = nil
    }

    func markComplete() {
        isCompleted = true
        completedAt = Date()
    }

    func markIncomplete() {
        isCompleted = false
        completedAt = nil
    }
}
