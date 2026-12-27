import Foundation

/// Today's list, read from the plan file that ani-plan keeps. Never written.
public struct DayPlan: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var text: String
        public var done: Bool

        public init(text: String, done: Bool) {
            self.text = text
            self.done = done
        }
    }

    public var items: [Item]
    public var open: [Item] { items.filter { !$0.done } }

    public init(items: [Item]) { self.items = items }

    /// The plan for the day `now` belongs to. Like ani-plan, a new day starts at
    /// the reset time: routines are open again and unfinished dated items move to today.
    public init(goals: String, now: Date, resetHour: Int = 4, resetMinute: Int = 0, calendar: Calendar = .current) {
        let shifted = now.addingTimeInterval(-Double(resetHour * 3600 + resetMinute * 60))
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: shifted)
        let today = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let weekday = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"][((parts.weekday ?? 1) - 1) % 7]

        enum Block { case none, daily(stale: Bool), dated }
        var block = Block.none
        var routines: [Item] = []
        var dated: [Item] = []
        for raw in goals.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if let m = line.wholeMatch(of: #/<!--\s*daily:start(?:\s+date=(\d{4}-\d{2}-\d{2}))?\s*-->/#) {
                // Marks from an earlier day say nothing about today.
                block = .daily(stale: m.output.1.map { $0 != today } ?? false)
                continue
            }
            if line.wholeMatch(of: #/<!--\s*dated:start\s*-->/#) != nil { block = .dated; continue }
            if line.wholeMatch(of: #/<!--\s*(?:daily|dated):end\s*-->/#) != nil { block = .none; continue }
            guard let m = line.wholeMatch(of: #/[-*] \[([ xX])\] (.*)/#) else { continue }
            let done = m.output.1 != " "
            var text = String(m.output.2)
            switch block {
            case .none:
                continue
            case .daily(let stale):
                if let tag = text.firstMatch(of: #/\s*<!--\s*days:\s*([^>]*?)\s*-->\s*$/#) {
                    let days = tag.output.1.lowercased().split(whereSeparator: { " ,".contains($0) })
                    text.removeSubrange(tag.range)
                    guard days.contains(where: { $0.hasPrefix(weekday) }) else { continue }
                }
                routines.append(Item(text: Self.clean(text), done: done && !stale))
            case .dated:
                guard let d = text.wholeMatch(of: #/(\d{4}-\d{2}-\d{2}) (.*)/#) else { continue }
                let date = String(d.output.1)
                guard date == today || (date < today && !done) else { continue }
                dated.append(Item(text: Self.clean(String(d.output.2)), done: done))
            }
        }
        items = (routines + dated).filter { !$0.text.isEmpty }
    }

    private static func clean(_ text: String) -> String {
        text.replacing(#/<!--.*?-->/#, with: "").trimmingCharacters(in: .whitespaces)
    }
}
