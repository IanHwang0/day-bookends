import Foundation

/// "Good morning, [name]. What's up with today?" split into the part the pen
/// writes and the line in plain type under it.
public struct MorningGreeting: Equatable, Sendable {
    public static let question = "What's up with today?"

    public var lettering: String
    public var line: String

    /// The pen knows a–z only. Other names, such as "지후", start the line below,
    /// so the words still read in order.
    public init(phrase: String, name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            lettering = phrase
            line = Self.question
        } else if name.count <= 12, PenScript.canWrite(name) {
            lettering = "\(phrase), \(name.lowercased())"
            line = Self.question
        } else {
            lettering = "\(phrase),"
            line = "\(name). \(Self.question)"
        }
    }
}
