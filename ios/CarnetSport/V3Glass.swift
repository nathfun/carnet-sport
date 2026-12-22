import SwiftUI
import UIKit

// MARK: - Vibrations : un seul endroit, avec un réglage pour les couper

enum Haptic {
    static var on: Bool { UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true }
    private static func run(_ f: @escaping @MainActor () -> Void) {
        guard on else { return }
        if Thread.isMainThread { MainActor.assumeIsolated { f() } } else { DispatchQueue.main.async { f() } }
    }
    /// Un choix qui change (onglet, sélecteur, + et −).
    static func select() { run { UISelectionFeedbackGenerator().selectionChanged() } }
    /// Une action (ouvrir, lancer, ajouter).
    static func hit(_ s: UIImpactFeedbackGenerator.FeedbackStyle = .light) { run { UIImpactFeedbackGenerator(style: s).impactOccurred() } }
    /// Un résultat (réussi, attention, raté).
    static func note(_ t: UINotificationFeedbackGenerator.FeedbackType) { run { UINotificationFeedbackGenerator().notificationOccurred(t) } }
    /// Record battu : deux coups puis la réussite, pour qu'on le reconnaisse sans regarder.
    static func record() {
        hit(.heavy)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { hit(.heavy) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { note(.success) }
    }
}

struct V3HapticToggle: View {
    @AppStorage("haptics") private var on = true
    var body: some View {
        Toggle(isOn: $on) {
            HStack(spacing: 14) {
                Image(systemName: "iphone.radiowaves.left.and.right").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                Text("Vibrations").font(.system(size: 17)).foregroundStyle(V3C.ink)
            }
        }.tint(V3C.accent).padding(.horizontal, 16).frame(minHeight: 50).onChange(of: on) { _, v in if v { Haptic.note(.success) } }
    }
}

// MARK: - Liquid Glass (iOS 26). Avant iOS 26, l'app garde son apparence d'origine.

/// Boutons de verre voisins : ils se rejoignent et se séparent en douceur. L'écart reste plus petit que celui de la mise en page, pour ne pas les coller au repos.
struct V3GlassGroup<Content: View>: View {
    var spacing: CGFloat = 6
    @ViewBuilder let content: () -> Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer(spacing: spacing) { content() } } else { content() }
    }
}

extension View {
    /// Donne un nom à une forme de verre, pour qu'elle se transforme en une autre.
    @ViewBuilder func v3GlassID(_ id: String, _ ns: Namespace.ID) -> some View {
        if #available(iOS 26.0, *) { self.glassEffectID(id, in: ns) } else { self }
    }
    /// Barre posée en bas d'une liste : le contenu s'estompe dessous.
    @ViewBuilder func v3BottomBar<B: View>(_ bar: B) -> some View {
        if #available(iOS 26.0, *) { self.safeAreaBar(edge: .bottom) { bar } }
        else { self.safeAreaInset(edge: .bottom) { bar.background(.ultraThinMaterial) } }
    }
    /// Barre d'onglets qui se réduit au défilement, avec la séance en cours juste au-dessus (comme la musique dans Apple Music).
    @ViewBuilder func v3Tabs<B: View>(session: Bool, old: B, open: @escaping () -> Void) -> some View {
        if #available(iOS 26.1, *) {
            self.tabBarMinimizeBehavior(.onScrollDown).tabViewBottomAccessory(isEnabled: session) { V3SessionAccessory(open: open) }
        } else if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown).overlay(alignment: .bottom) { if session { old } }
        } else {
            self.overlay(alignment: .bottom) { if session { old } }
        }
    }
}

@available(iOS 26.0, *)
struct V3SessionAccessory: View {
    let open: () -> Void
    @ObservedObject private var ui = PhoneUI.shared
    @Environment(\.tabViewBottomAccessoryPlacement) private var place
    var body: some View {
        Button { Haptic.hit(.medium); open() } label: {
            HStack(spacing: 10) {
                Image(systemName: "figure.strengthtraining.traditional").foregroundStyle(V3C.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(ui.session.session ?? "Séance en cours").font(.subheadline.weight(.semibold)).lineLimit(1)
                    if place != .inline { Text(ui.session.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 6)
                if place != .inline { Text("Reprendre").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accent) }
            }.padding(.horizontal, 16).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(V3C.ink).accessibilityLabel("Reprendre la séance en cours")
    }
}

/// Fond d'une petite fenêtre : le verre du système la remplit sur iOS 26.
struct V3SheetBackground: View {
    var body: some View { if #available(iOS 26.0, *) { Color.clear } else { V3Background() } }
}
