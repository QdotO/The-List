import Foundation

struct ListItemInputParser {
    var calendar: Calendar = .current
    var now: () -> Date = Date.init

    func parse(_ text: String) -> ParsedItem {
        var result = ParsedItem(title: text)
        let lowercased = text.lowercased()

        if lowercased.contains("buy") || lowercased.contains("need") || lowercased.contains("get") {
            if lowercased.contains("grocery") || lowercased.contains("food")
                || lowercased.contains("milk") || lowercased.contains("bread")
                || lowercased.contains("eggs") || lowercased.contains("fruit")
            {
                result.category = .grocery
            } else {
                result.category = .shopping
            }
        }

        if lowercased.contains("house") || lowercased.contains("home")
            || lowercased.contains("clean") || lowercased.contains("fix")
            || lowercased.contains("batteries") || lowercased.contains("decoration")
        {
            result.category = .household
        }

        if lowercased.contains("remember") || lowercased.contains("don't forget")
            || lowercased.contains("remind")
        {
            result.category = .reminder
        }

        if lowercased.contains("note:") || lowercased.contains("idea:") {
            result.category = .note
        }

        if lowercased.contains("urgent") || lowercased.contains("asap")
            || lowercased.contains("important")
        {
            result.priority = .high
        }

        let referenceDate = now()
        if lowercased.contains("today") {
            result.expirationType = .today
            result.expirationDate = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: referenceDate)
                ?? referenceDate
        } else if lowercased.contains("this week") || lowercased.contains("soon") {
            result.expirationType = .thisWeek
            result.expirationDate = calendar.date(byAdding: .day, value: 7, to: referenceDate)
                ?? referenceDate
        }

        return result
    }
}
