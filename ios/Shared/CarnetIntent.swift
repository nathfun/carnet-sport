import AppIntents
import Foundation

/// Boutons de la Live Activity (✓ série, +15 s, passer le repos).
/// Le système exécute l'action dans l'app, qui la transmet à l'app web.
struct CarnetActionIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Action de séance"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Action")
    var action: String

    init() { action = "" }
    init(action: String) { self.action = action }

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXT
        await MainActor.run { NativeBridge.shared.perform(action: action) }
        #endif
        return .result()
    }
}
