import SwiftUI

/// Page administrateur : combien de comptes, et retrouver quelqu'un par son pseudo ou son prénom.
/// Le serveur rend 30 comptes à la fois, la suite se charge en descendant.
struct V3AccountsPage: View {
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var q = ""
    @State private var users: [V3Store.AdUser] = []
    @State private var total: Int?
    @State private var recent = 0
    @State private var found = 0
    @State private var loading = true
    @State private var error = ""

    private var asked: String { q.trimmingCharacters(in: .whitespaces) }
    private func load(_ skip: Int) { loading = true; error = ""; ui.command("acctx", "adpage", extra: ["q": asked, "skip": skip]) }

    var body: some View {
        V3Page(title: "Comptes") {
            VStack(alignment: .leading, spacing: 4) {
                Text(total.map { $0.formatted(.number.locale(Locale(identifier: "fr_FR"))) } ?? "…").v3Rounded(44, .bold).foregroundStyle(V3C.ink).contentTransition(.numericText())
                Text((total ?? 0) > 1 ? "comptes créés" : "compte créé").font(.subheadline).foregroundStyle(.secondary)
                if recent > 0 { Text("+ \(recent) ces 7 derniers jours").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.green) }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card().accessibilityElement(children: .combine)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Pseudo ou prénom", text: $q).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.search)
                if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel("Effacer") }
            }.padding(.leading, 16).padding(.trailing, 6).frame(minHeight: 50).v3Card()
            if !error.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(error).font(.subheadline).foregroundStyle(.secondary)
                    Button("Réessayer") { load(0) }.font(.subheadline.weight(.semibold))
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else if users.isEmpty {
                Group { if loading { ProgressView() } else { Text(asked.isEmpty ? "Aucun compte." : "Personne ne correspond à « \(asked) ».").font(.subheadline).foregroundStyle(.secondary) } }
                    .frame(maxWidth: .infinity).padding(24)
            } else {
                V3Header(asked.isEmpty ? "Du plus récent au plus ancien" : "\(found) résultat\(found > 1 ? "s" : "")")
                LazyVStack(spacing: 0) {
                    ForEach(users, id: \.u) { u in
                        row(u).onAppear { if u.u == users.last?.u, users.count < found, !loading { load(users.count) } }
                        if u.u != users.last?.u { Divider().padding(.leading, 68) }
                    }
                }.v3Card()
                if loading { ProgressView().frame(maxWidth: .infinity) }
            }
        }
        // Une courte attente évite une demande au serveur à chaque lettre.
        .task(id: q) {
            if total != nil { try? await Task.sleep(for: .milliseconds(300)) }
            if !Task.isCancelled { load(0) }
        }
        .onChange(of: store.acctRes) { _, r in
            guard let r, r.a == "adpage", r.q == asked else { return }
            loading = false
            guard r.ok else { error = r.msg; return }
            let new = r.users ?? [], first = (r.skip ?? 0) == 0
            // Quelqu'un peut s'inscrire entre deux pages : le même compte ne doit pas revenir deux fois.
            let seen = Set(users.map(\.u))
            withAnimation(.snappy) {
                total = r.total; recent = r.recent ?? 0; found = r.found ?? new.count
                if first { users = new } else { users += new.filter { !seen.contains($0.u) } }
            }
        }
    }

    private func row(_ u: V3Store.AdUser) -> some View {
        HStack(spacing: 12) {
            Text(String((u.name.isEmpty ? u.u : u.name).prefix(1)).uppercased()).font(.headline).foregroundStyle(V3C.accentSoft)
                .frame(width: 40, height: 40).background(V3C.accentSoft.opacity(0.15), in: Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(u.name.isEmpty ? u.u : u.name).font(.body.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1)
                Text("@" + u.u + (u.admin ? " · administrateur" : "")).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                if let c = u.created, c > 0 { Text(Date(timeIntervalSince1970: c / 1000).formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "fr_FR")))) }
                if let v = ["apple": "Apple", "google": "Google", "mail": "E-mail"][u.via ?? ""] { Text(v) }
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(.horizontal, 16).padding(.vertical, 11).accessibilityElement(children: .combine)
    }
}
