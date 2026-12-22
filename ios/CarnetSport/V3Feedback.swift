import SwiftUI

// MARK: - Signaler un problème (serveur : /social/feedback)

struct V3FeedbackPage: View {
    @ObservedObject private var soc = Social.shared
    @State private var text = ""
    @State private var busy = false
    @State private var sent = false
    @State private var error = ""
    @FocusState private var focus: Bool
    /// Envoyé avec le message, et montré à la personne.
    private var info: String {
        var s = utsname(); uname(&s)
        let model = withUnsafePointer(to: &s.machine) { $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) } }
        let b = Bundle.main
        return "Version \(b.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?") (\(b.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?")), iOS \(UIDevice.current.systemVersion), \(model)"
    }
    private var clean: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var body: some View {
        V3Page(title: "Signaler un problème") {
            if sent {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 40)).foregroundStyle(V3C.green)
                    Text("Merci, c'est envoyé").font(.title2.weight(.bold))
                    Text("Ton message aide vraiment à améliorer l'app.").foregroundStyle(.secondary)
                    Button("Écrire un autre message") { withAnimation { text = ""; sent = false } }.buttonStyle(CoachSoftButton()).padding(.top, 6)
                }.padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else {
                Text("Un bug, une idée, quelque chose de pas clair ? Dis ce que tu faisais et ce qui s'est passé.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                TextField("Par exemple : pendant ma séance, j'ai touché…", text: $text, axis: .vertical).lineLimit(6...14).focused($focus).padding(16).v3Card()
                    .onChange(of: text) { _, t in if t.count > 2000 { text = String(t.prefix(2000)) } }
                Text("Envoyé avec ton message : ton pseudo et « \(info) ». N'écris pas de mot de passe.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
                Button { send() } label: { HStack { if busy { ProgressView().tint(.white) }; Text("Envoyer") } }.buttonStyle(V3PrimaryStyle(height: 54)).disabled(busy || clean.count < 3).opacity(clean.count < 3 ? 0.5 : 1)
            }
        }.scrollDismissesKeyboard(.interactively)
    }
    func send() {
        focus = false; busy = true; error = ""
        Task { @MainActor in
            do { _ = try await soc.call("/social/feedback", "POST", ["txt": clean, "info": info]); UINotificationFeedbackGenerator().notificationOccurred(.success); withAnimation { sent = true } }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}

/// Réservé à l'administrateur (le serveur refuse les autres).
struct V3FeedbackListPage: View {
    struct Item: Decodable, Identifiable { let id, u, name, txt, info: String; let t: Double }
    @ObservedObject private var soc = Social.shared
    @State private var list: [Item]?
    @State private var error = ""
    var body: some View {
        V3Page(title: "Messages reçus") {
            if let list {
                if list.isEmpty { Text("Rien pour l'instant.").foregroundStyle(.secondary) }
                ForEach(list) { m in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text("\(m.name) · @\(m.u)").font(.subheadline.weight(.semibold)); Spacer(); Text(CoachC.day(m.t, "d MMM, HH:mm")).font(.caption).foregroundStyle(.secondary) }
                        Text(m.txt).textSelection(.enabled)
                        Text(m.info).font(.caption).foregroundStyle(.secondary)
                        Button("C'est réglé, effacer") { load(["id": m.id]) }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
                }
            } else if error.isEmpty { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
            if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
        }.task { load(nil) }
    }
    func load(_ del: [String: Any]?) {
        error = ""
        Task { @MainActor in
            do { let d = try await soc.call("/social/feedbacks", del == nil ? "GET" : "POST", del ?? [:]); let v = try JSONDecoder().decode([Item].self, from: d); withAnimation { list = v } }
            catch { self.error = error.localizedDescription }
        }
    }
}
