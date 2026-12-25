import AppIntents
import SwiftUI
import WidgetKit

// Commandes du Centre de contrôle, de l'écran verrouillé et du bouton Action (iOS 18).

@available(iOS 18.0, *)
struct StartControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AntaresStart") {
            ControlWidgetButton(action: StartSessionIntent()) { Label("Ma séance", systemImage: "dumbbell.fill") }
                .tint(.orange)
        }
        .displayName("Ma séance")
        .description("Lance la séance du jour, ou reprend celle en cours.")
    }
}

@available(iOS 18.0, *)
struct ValidateControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AntaresValidate") {
            ControlWidgetButton(action: CarnetActionIntent(action: "validate")) { Label("Valider la série", systemImage: "checkmark.circle.fill") }
                .tint(.orange)
        }
        .displayName("Valider la série")
        .description("Coche la série en cours et lance le repos, sans ouvrir l'app.")
    }
}
