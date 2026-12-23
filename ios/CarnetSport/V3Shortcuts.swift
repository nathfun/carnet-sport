import AppIntents

// MARK: - Bouton Action, Siri, Spotlight et app Raccourcis

/// Ouvre l'app et lance la séance prévue aujourd'hui. Une séance déjà en cours est reprise.
struct StartSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Démarrer ma séance"
    static let description: IntentDescription? = IntentDescription("Lance la séance prévue aujourd'hui, ou reprend celle en cours.")
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        PhoneUI.shared.launch()
        return .result()
    }
}

/// Valide la série en cours sans ouvrir l'app : le repos part, l'écran verrouillé suit.
struct ValidateSetIntent: AppIntent {
    static let title: LocalizedStringResource = "Valider la série"
    static let description: IntentDescription? = IntentDescription("Coche la série en cours et lance le repos, sans ouvrir l'app.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard PhoneUI.shared.session.active else { return .result(dialog: "Aucune séance en cours.") }
        NativeBridge.shared.perform(action: "validate")
        return .result(dialog: "Série validée.")
    }
}

struct AntaresShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartSessionIntent(),
                    phrases: ["Démarre ma séance avec \(.applicationName)", "Lance ma séance \(.applicationName)", "Commence \(.applicationName)"],
                    shortTitle: "Démarrer ma séance", systemImageName: "figure.strengthtraining.traditional")
        AppShortcut(intent: ValidateSetIntent(),
                    phrases: ["Valide ma série avec \(.applicationName)", "Série finie \(.applicationName)"],
                    shortTitle: "Valider la série", systemImageName: "checkmark.circle")
    }
}
