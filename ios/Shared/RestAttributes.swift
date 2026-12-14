import ActivityKit
import Foundation

/// Live Activity de la séance : écran verrouillé + Dynamic Island.
struct RestAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var exercise: String
        var detail: String
        var restEnd: Date?
        var restTotal: Double
        var progress: Double   // séries faites / total
        var next: String
    }
    var session: String
}
