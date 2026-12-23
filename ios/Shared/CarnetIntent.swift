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

/// Bouton du Centre de contrôle et du bouton Action : ouvre l'app sur la séance du jour, ou sur celle en cours.
struct StartSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Ouvrir ma séance"
    static let openAppWhenRun: Bool = true
    /// « Lancer ma séance » existe déjà dans Raccourcis : pas de doublon.
    static let isDiscoverable: Bool = false

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET_EXT
        PhoneUI.shared.launch()
        #endif
        return .result()
    }
}
