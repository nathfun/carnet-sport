import SwiftUI

// MARK: - « Ma salle » : le matériel disponible, et les exercices qui vont avec (moteur : salle.js)

struct SalleAlt: Decodable, Identifiable, Hashable { let id, n, eq: String }
struct SalleIssue: Decodable, Identifiable {
    let sid, p: String; let i: Int; let id, n, why: String; let alts: [SalleAlt]
    var key: String { "\(sid)-\(i)-\(id)" }
}
struct Salle: Decodable {
    struct Item: Decodable { let k, n, e: String; var on: Bool; let x: Int }
    struct Group: Decodable { let t: String; var more: Bool?; var items: [Item] }
    var home: Bool?
    let set, sure: Bool; let chain, club, kind: String; var brands: String?; let can, total: Int
    let groups: [Group]; let issues: [SalleIssue]
    var title: String { chain.isEmpty ? "Ma salle" : home == true ? "À la maison" : club.isEmpty ? chain : "\(chain) · \(club)" }
}
/// Le matériel à cocher quand on s'entraîne chez soi.
struct SalleHouse: Decodable { let home: Bool; var groups: [Salle.Group] }
struct SalleAlts: Decodable { let set, ok: Bool; let why: String; let list: [SalleAlt] }

struct V3SallePage: View {
    @ObservedObject private var nut = Nut.shared
    @ObservedObject private var soc = Social.shared
    @State private var d: Salle?
    @State private var pick = false
    /// Remplaçant choisi pour chaque exercice infaisable ; vide = ne pas toucher.
    @State private var choice: [String: String] = [:]
    @State private var error = ""
    var body: some View {
        V3Page(title: d?.home == true ? "Mon matériel" : "Ma salle") {
            if let d {
                if d.set { header(d); if !d.issues.isEmpty { swaps(d) }; V3KitList(groups: d.groups) { k, on in run("sallekit", ["k": k, "on": on]) } } else { empty }
            } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
            if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
        }
        .task { await load() }
        .sheet(isPresented: $pick, onDismiss: { Task { await load() } }) {
            SGymPicker(current: d.map { SGym(chain: $0.chain, club: $0.club) }, onboarding: false, local: true) { g in if let g { run("salleset", ["chain": g.chain, "club": g.club]) } }
        }
    }

    var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            V3Glyph("🏟️", size: 44)
            Text("Où t'entraînes-tu ?").font(.title2.weight(.bold))
            Text("En salle ou à la maison : dis-moi ce que tu as sous la main. La bibliothèque, tes programmes et les remplaçants s'adapteront.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Choisir") { pick = true }.buttonStyle(V3PrimaryStyle(height: 52))
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }

    func header(_ d: Salle) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(d.title).font(.title3.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    Text(d.sure ? "Réglé par toi" : d.home == true ? "À compléter" : "Réglé d'après l'enseigne").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button("Changer") { pick = true }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(d.can)").v3Rounded(38, .bold).contentTransition(.numericText())
                Text(d.chain.isEmpty || d.chain == "Chez moi" ? "exercices adaptés à ton matériel" : "exercices adaptés à ta salle \(d.chain)").font(.subheadline).foregroundStyle(.secondary)
            }
            GeometryReader { g in
                Capsule().fill(V3C.fill).overlay(alignment: .leading) {
                    Capsule().fill(V3C.accentGradient).frame(width: max(0, g.size.width * CGFloat(d.can) / CGFloat(max(d.total, 1))))
                }
            }.frame(height: 8)
            if let b = d.brands, !b.isEmpty { Label("Machines chez \(d.chain) : \(b)", systemImage: "dumbbell").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            if !d.sure {
                Text(d.home == true ? "J'ai supposé des haltères et des élastiques. Coche plus bas ce que tu as vraiment." : "Je ne connais pas ton club en détail : c'est un point de départ. Coche ou décoche plus bas ce qui est différent chez toi.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button { run("sallesure") } label: { Text("La liste est bonne").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 42) }
                    .buttonStyle(.plain).foregroundStyle(V3C.ink).background(V3C.fill, in: Capsule())
            }
        }.padding(18).v3Card()
    }

    @ViewBuilder func swaps(_ d: Salle) -> some View {
        let todo = d.issues.filter { !$0.alts.isEmpty && target($0) != "" }
        V3Header("À remplacer dans tes séances · \(d.issues.count)")
        V3Group {
            ForEach(Array(d.issues.enumerated()), id: \.element.key) { n, x in
                if n > 0 { V3Divider() }
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(x.n).font(.callout.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                        Text("\(x.p) · il manque : \(x.why.lowercased())").font(.footnote).foregroundStyle(.secondary)
                    }
                    if x.alts.isEmpty { Text("Aucun équivalent avec ton matériel.").font(.footnote).foregroundStyle(.secondary) }
                    else {
                        Menu {
                            ForEach(x.alts) { a in Button { choice[x.key] = a.id } label: { if target(x) == a.id { Label(a.n, systemImage: "checkmark") } else { Text(a.n) } } }
                            Button("Garder tel quel") { choice[x.key] = "" }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.triangle.2.circlepath").font(.footnote.weight(.bold)).foregroundStyle(V3C.accent)
                                Text(x.alts.first { $0.id == target(x) }?.n ?? "Garder tel quel").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }.padding(.horizontal, 14).frame(minHeight: 44).background(V3C.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }.padding(14)
            }
        }
        if !todo.isEmpty {
            Button(todo.count == 1 ? "Remplacer cet exercice" : "Remplacer ces \(todo.count) exercices") {
                Haptic.note(.success)
                run("salleswap", ["list": todo.map { ["sid": $0.sid, "i": $0.i, "id": $0.id, "to": target($0)] as [String: Any] }])
            }.buttonStyle(V3PrimaryStyle(height: 52))
            Text("Tes séries, répétitions et temps de repos sont gardés. Ton historique ne change pas.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }
    func target(_ x: SalleIssue) -> String { choice[x.key] ?? x.alts.first?.id ?? "" }

    func load() async {
        var v = await nut.get(Salle.self, "salle")
        // salle déjà choisie dans le social : on part de là
        if let s = v, !s.set, let g = soc.me?.privacy.gym, !g.chain.isEmpty { v = (try? await nut.call(Salle.self, "salleset", ["chain": g.chain, "club": g.club])) ?? v }
        if let v { d = v } else if d == nil { error = "Impossible de charger ta salle. Reviens en arrière et réessaie." }
    }
    func run(_ fn: String, _ a: [String: Any] = [:]) {
        Task {
            do { let v = try await nut.call(Salle.self, fn, a); error = ""; withAnimation(V3Motion.pass) { d = v }; nut.rev += 1 }
            catch { self.error = "Ce changement n'a pas été enregistré. Réessaie." }
        }
    }
}

/// La liste du matériel à cocher : la même dans « Ma salle » et quand on choisit « À la maison ».
struct V3KitList: View {
    let groups: [Salle.Group]
    let set: (String, Bool) -> Void
    @State private var open = false
    var body: some View {
        ForEach(groups, id: \.t) { g in
            // le matériel rare reste replié, sauf s'il est déjà coché
            if g.more == true && !open && !g.items.contains(where: { $0.on }) {
                Button { Haptic.select(); withAnimation(V3Motion.pass) { open = true } } label: {
                    HStack { Text(g.t).font(.callout.weight(.semibold)); Spacer(); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.secondary) }
                        .foregroundStyle(V3C.ink).padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
                }.buttonStyle(.plain).v3Card()
            } else {
                V3Header(g.t)
                V3Group {
                    ForEach(Array(g.items.enumerated()), id: \.element.k) { n, x in
                        if n > 0 { V3Divider(inset: 66) }
                        Toggle(isOn: Binding(get: { x.on }, set: { on in Haptic.select(); set(x.k, on) })) {
                            HStack(spacing: 12) {
                                NEmoji(e: x.e, size: 38)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(x.n).font(.callout.weight(.semibold))
                                    Text("\(x.x) exercice\(x.x > 1 ? "s" : "")").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }.tint(V3C.accent).padding(.horizontal, 14).padding(.vertical, 8)
                    }
                }
            }
        }
    }
}

/// Dans la fiche d'un exercice : ce qui peut le remplacer avec le matériel de la salle.
struct V3SalleAlts: View {
    let id: String
    let open: (V3.LibEx) -> Void
    @ObservedObject private var store = V3Store.shared
    @State private var d: SalleAlts?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let d, !d.list.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(symbol: d.ok ? "repeat" : "mappin.and.ellipse", d.ok ? "Machine prise ? À la place" : "Pas avec ton matériel").font(.headline)
                    if !d.ok { Text("Il manque : \(d.why.lowercased()). Avec ton matériel, tu peux faire :").font(.footnote).foregroundStyle(.secondary) }
                }
                ForEach(d.list) { a in
                    Button { if let e = store.data?.lib.first(where: { $0.id == a.id }) { open(e) } } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(a.n).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                                Text(a.eq).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
        .padding(d?.list.isEmpty == false ? 16 : 0).frame(maxWidth: .infinity, alignment: .leading)
        .background { if d?.list.isEmpty == false { Color.clear.v3Card() } }
        .task(id: id) { d = await Nut.shared.get(SalleAlts.self, "sallealts", ["id": id]) }
    }
}

/// Bouton « Ma salle » des listes d'exercices : ne garder que le faisable.
struct V3SalleChip: View {
    @Binding var on: Bool
    var body: some View {
        Button { Haptic.select(); withAnimation(V3Motion.pass) { on.toggle() } } label: {
            HStack(spacing: 6) { Image(systemName: on ? "checkmark.circle.fill" : "circle"); Text("Faisable avec mon matériel") }
                .font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 34)
                .foregroundStyle(on ? V3C.accentSoft : V3C.ink).background(on ? AnyShapeStyle(V3C.accent.opacity(0.16)) : AnyShapeStyle(V3C.fill), in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
