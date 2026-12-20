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
        // style V3
        var kg: String?
        var reps: String?
        var setIndex: Int?
        var setCount: Int?
        var exIndex: Int?
        var exCount: Int?
        var start: Date?
        var palette: String?
    }
    var session: String
}
