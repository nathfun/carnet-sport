import SwiftUI

// MARK: - Braize Solo : reprendre les séances de l'ancienne app solo (moteur : solo.js, serveur : /solo/log)

/// D'abord un compte de ce qui manque, puis la reprise seulement si la personne le demande. L'ancien serveur n'est jamais modifié.
struct V3SoloImport: View {
    struct Count: Decodable { let n, gym, run, bike: Int }
    struct Found: Decodable { let done, same, gone, doubt: Int; let add: Count }
    struct Done: Decodable { let done: Int }
    @State private var done = 0
    @State private var found: Found?
    @State private var busy = false
    @State private var withDoubt = false
    @State private var askUndo = false
    @State private var error = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mes anciennes séances").font(.headline)
            if done > 0 {
                Text("\(done) séance\(done > 1 ? "s" : "") reprise\(done > 1 ? "s" : "") de ton ancienne app. Tu les retrouves aussi dans Braize.").note()
                button("Annuler la reprise") { askUndo = true }
            } else if let f = found {
                result(f)
            } else {
                Text("L'app compare ton ancienne app solo avec ton compte et te montre ce qui manque. Rien n'est ajouté sans ton accord.").note()
                button("Chercher") { search() }
            }
            if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        .task { if let s = await Nut.shared.get(Done.self, "solostate") { done = s.done } }
        .confirmationDialog("Annuler la reprise ?", isPresented: $askUndo, titleVisibility: .visible) {
            Button("Retirer ces séances", role: .destructive) { run("soloundo") }
        } message: { Text("Les séances reprises sont retirées de ton compte. Les sorties venues de Strava ou d'Apple Santé restent. Tu pourras recommencer.") }
    }

    @ViewBuilder private func result(_ f: Found) -> some View {
        let n = f.add.n + (withDoubt ? f.doubt : 0)
        if f.add.n + f.doubt == 0 {
            Text("Rien ne manque : tes \(f.same) anciennes séances sont déjà dans ton compte.").note()
        } else {
            Text(f.add.n == 0 ? "Aucune séance ne manque à coup sûr." : "Il manque \(f.add.n) séance\(f.add.n > 1 ? "s" : "") : \(parts(f.add)).").font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            Text("\(f.same) déjà dans ton compte\(f.gone > 0 ? ", \(f.gone) que tu avais supprimée\(f.gone > 1 ? "s" : "")" : ""). Les séances reprises restent masquées à tes amis.").note()
            if f.doubt > 0 {
                Toggle(isOn: $withDoubt) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(f.doubt > 1 ? "Ajouter aussi \(f.doubt) séances ressemblantes" : "Ajouter aussi 1 séance ressemblante").font(.callout)
                        Text("Même jour qu'une séance de ton compte : sans doute des doubles").font(.caption).foregroundStyle(.secondary)
                    }
                }.tint(V3C.accent)
            }
            if n > 0 { button("Reprendre \(n) séance\(n > 1 ? "s" : "")") { run("solotake", ["doubt": withDoubt]) } }
        }
    }
    private func parts(_ c: Count) -> String {
        [(c.gym, "de muscu"), (c.run, "de course"), (c.bike, "de vélo")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
    }
    private func button(_ title: String, _ go: @escaping () -> Void) -> some View {
        Button { Haptic.hit(.light); go() } label: {
            HStack(spacing: 6) { if busy { ProgressView() }; Text(title) }.font(.headline).frame(maxWidth: .infinity).frame(height: 46)
        }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true).disabled(busy)
    }
    private func search() {
        busy = true; error = ""
        Task {
            // La synchro passe d'abord : il faut comparer avec le compte à jour.
            do { let f = try await Nut.shared.call(Found.self, "solocheck", wait: 60); withAnimation(V3Motion.pass) { found = f; done = f.done } }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
    private func run(_ fn: String, _ a: [String: Any] = [:]) {
        busy = true; error = ""
        Task {
            do { let r = try await Nut.shared.call(Done.self, fn, a, wait: 30); withAnimation(V3Motion.pass) { done = r.done; found = nil }; Haptic.note(.success) }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}

private extension Text {
    func note() -> some View { font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
}
