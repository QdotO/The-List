import Foundation

// MARK: - Parsed Item Helper
struct ParsedItem {
    var title: String
    var notes: String = ""
    var category: ListCategory?
    var priority: ListPriority = .medium
    var expirationType: ExpirationType = .none
    var expirationDate: Date?
}

struct ThrowPreview: Identifiable {
    let id = UUID()
    let title: String
    let category: ListCategory
}

enum CategorySuggestionDecision: Equatable {
    case useSuggestion(ListCategory)
    case keepCurrent(ListCategory)
}
