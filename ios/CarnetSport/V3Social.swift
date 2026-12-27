import SwiftUI
import VisionKit

// MARK: - Social (V2) : fil d'actu, profils, amis, confidentialité, salle, classement.
// Les requêtes passent par la page web (op « soc »), qui ajoute le jeton du compte.

struct SGym: Codable, Hashable { var chain: String; var club: String }
struct SShare: Codable { var gym: Bool?; var run: Bool?; var bike: Bool?; var loads: Bool?; var prs: Bool?; var rank: Bool? }
struct SPriv: Decodable { var vis: String?; var share: SShare?; var bio: String?; var gym: SGym? }
struct SPerson: Decodable, Identifiable, Hashable { let u: String; let name: String; var rel: String?; var vis: String?; var id: String { u } }
struct SMe: Decodable {
    var privacy: SPriv
    var friends: [SPerson] = [], incoming: [SPerson] = [], out: [SPerson] = [], following: [SPerson] = [], followers: [SPerson] = [], blocked: [SPerson] = []
    var reports = 0
    enum K: String, CodingKey { case privacy, friends, incoming = "in", out, following, followers, blocked, reports }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        privacy = (try? c.decode(SPriv.self, forKey: .privacy)) ?? SPriv()
        func l(_ k: K) -> [SPerson] { ((try? c.decodeIfPresent([SPerson].self, forKey: k)) ?? nil) ?? [] }
        friends = l(.friends); incoming = l(.incoming); out = l(.out); following = l(.following); followers = l(.followers); blocked = l(.blocked)
        reports = ((try? c.decodeIfPresent(Int.self, forKey: .reports)) ?? nil) ?? 0
    }
}
struct SSet: Decodable, Hashable { var kg: Double?; var r: Double?; var t: String? }
struct SExo: Decodable, Hashable { var i: String?; var n: String; var best: String?; var sets: Int?; var s: [SSet]? }
struct SAct: Decodable, Identifiable, Hashable {
    var id: String; var kind: String; var name: String; var start: Double; var end: Double?
    var nex: Int?; var nsets: Int?; var feel: String?; var exos: [SExo]?; var vol: Double?; var prs: [String]?
    var km: Double?; var sec: Double?; var elev: Double?
    var txt: String?; var ph: [String]?
    var owner: String; var ownerName: String?; var likes: Int?; var liked: Bool?; var comments: Int?
    var key: String { owner + "/" + id }
}
struct SComment: Decodable, Identifiable, Hashable { var id: String; var u: String; var name: String; var t: Double; var txt: String; var edited: Double?; var re: String? }
struct SActDetail: Decodable { var act: SAct; var likes: [String]; var liked: Bool; var comments: [SComment] }
struct SReact: Decodable { var likes: Int; var liked: Bool; var comments: [SComment] }
struct SStats: Decodable { var gym: Int?; var run: Double?; var bike: Double?; var n: Int? }
struct SProfile: Decodable {
    var u: String; var name: String; var bio: String?; var vis: String?; var rel: String?; var visible: Bool?
    var since: Double?; var gym: SGym?; var friends: Int?; var followers: Int?; var stats: SStats?; var acts: [SAct]?
}
struct SNotif: Decodable, Hashable { var type: String; var from: String?; var fromName: String?; var t: Double; var act: String?; var actName: String?; var own: String?; var txt: String?; var fresh: Bool? }
struct SGymRes: Decodable { var gym: SGym?; var people: [SPerson] }
struct SRankRow: Decodable, Hashable { var u: String; var name: String; var vol: Double; var n: Int; var me: Bool }
struct SRank: Decodable { var gym: SGym?; var rows: [SRankRow] }
struct SRel: Decodable { var ok: Bool?; var rel: String? }

@MainActor final class Social: ObservableObject {
    static let shared = Social()
    @Published var feed: [SAct] = []
    struct SMine { let on: Bool; let count: Int; let at: Date }
    /// Mes réactions récentes, par séance.
    @Published private(set) var reacts: [String: SMine] = [:]
    /// Commentaires déjà lus, par séance : la carte du fil et la page montrent toujours la même chose.
    @Published var talks: [String: [SComment]] = [:]
    private var liking: Set<String> = []
    @Published var me: SMe?
    @Published var gymPeople: [SPerson] = []
    @Published var notifs: [SNotif] = []
    @Published var loaded = false
    /// Le fil arrive par pages de 15. `end` : il n'y a plus rien à charger.
    @Published var end = false
    @Published var moreFailed = false
    private var loadingMore = false
    private var pulsing = false
    private var feedTurn = 0
    static let page = 15
    @Published var error: String?
    @Published var openProfile: String?
    @Published var avatars: [String: UIImage] = [:]
    @Published var pros: Set<String> = []
    private var asked: Set<String> = []
    func reset() { feed = []; talks = [:]; end = false; moreFailed = false; feedTurn += 1; me = nil; gymPeople = []; notifs = []; loaded = false; avatars = [:]; pros = []; asked = [] }
    /// Photo de profil d'une autre personne (une fois par session, puis en cache).
    func loadAvatar(_ u: String) {
        guard !u.isEmpty, !asked.contains(u) else { return }
        asked.insert(u)
        Task { @MainActor in
            struct A: Decodable { var img: String?; var pro: Bool? }
            guard let a = try? await get(A.self, "/social/avatar/\(u)") else { return }
            if a.pro == true { pros.insert(u) }
            if let s = a.img, let d = Data(base64Encoded: s), let img = UIImage(data: d) { avatars[u] = img }
        }
    }
    /// Envoie (ou retire) ma photo pour que les autres la voient. Petite image carrée.
    func uploadAvatar(_ img: UIImage?) async {
        guard let img else { _ = try? await call("/social/avatar", "POST", ["img": NSNull()]); return }
        let s: CGFloat = 240
        let small = UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { _ in img.draw(in: CGRect(x: 0, y: 0, width: s, height: s)) }
        guard let d = small.jpegData(compressionQuality: 0.72) else { return }
        if (try? await call("/social/avatar", "POST", ["img": d.base64EncodedString()])) != nil { UserDefaults.standard.set(true, forKey: "avatarSent") }
    }
    private var waiting: [String: CheckedContinuation<Data, Error>] = [:]
    struct Err: LocalizedError { let msg: String; var errorDescription: String? { msg } }

    func call(_ path: String, _ method: String = "GET", _ body: [String: Any] = [:]) async throws -> Data {
        let rid = UUID().uuidString
        return try await withCheckedThrowingContinuation { (c: CheckedContinuation<Data, Error>) in
            waiting[rid] = c
            PhoneUI.shared.command("soc", "", extra: ["rid": rid, "path": path, "method": method, "body": body])
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                if let w = self.waiting.removeValue(forKey: rid) { w.resume(throwing: Err(msg: "Le serveur ne répond pas. Vérifie ta connexion.")) }
            }
        }
    }
    func receive(_ body: [String: Any]) {
        guard let rid = body["rid"] as? String, let c = waiting.removeValue(forKey: rid) else { return }
        if body["ok"] as? Bool == true {
            let raw = body["data"] ?? NSNull()
            let data = (raw is NSNull) ? Data("null".utf8) : ((try? JSONSerialization.data(withJSONObject: raw, options: [.fragmentsAllowed])) ?? Data("null".utf8))
            c.resume(returning: data)
        } else { c.resume(throwing: Err(msg: body["err"] as? String ?? "Erreur")) }
    }
    func get<T: Decodable>(_ t: T.Type, _ path: String, _ method: String = "GET", _ body: [String: Any] = [:]) async throws -> T {
        try JSONDecoder().decode(T.self, from: try await call(path, method, body))
    }

    /// Les demandes en attente comptent déjà par elles-mêmes.
    var fresh: Int { notifs.filter { $0.fresh == true && $0.type != "req" }.count + (me?.incoming.count ?? 0) }

    func refresh() async {
        // On recharge autant de séances qu'il y en a déjà, pour ne pas faire sauter la page.
        let size = min(60, max(Self.page, feed.count))
        feedTurn += 1; let turn = feedTurn
        do {
            async let f = get([SAct].self, "/social/feed?n=\(size)")
            async let m = get(SMe.self, "/social/me")
            async let n = get([SNotif].self, "/notifs")
            let (ff, mm, nn) = try await (f, m, n)
            if turn == feedTurn { settle(ff.map(\.key)); feed = ff; end = ff.count < size; moreFailed = false }
            me = mm; notifs = nn; error = nil; loaded = true
            if !UserDefaults.standard.bool(forKey: "avatarSent"), let img = ProfilePhoto.shared.image { await uploadAvatar(img) }
            if mm.privacy.gym != nil, let g = try? await get(SGymRes.self, "/social/gym") { gymPeople = g.people } else { gymPeople = [] }
        } catch { self.error = error.localizedDescription; loaded = true }
    }
    /// La suite du fil, demandée quand on approche du bas.
    func more() async {
        guard loaded, !end, !loadingMore, let last = feed.last else { return }
        loadingMore = true; moreFailed = false
        defer { loadingMore = false }
        let turn = feedTurn
        var c = URLComponents(); c.path = "/social/feed"
        c.queryItems = [.init(name: "n", value: "\(Self.page)"), .init(name: "at", value: "\(last.start)"), .init(name: "k", value: last.key)]
        do {
            let next = try await get([SAct].self, c.string ?? "/social/feed")
            guard turn == feedTurn else { return } // le fil a été rechargé entre-temps
            let had = Set(feed.map(\.key))
            let fresh = next.filter { !had.contains($0.key) }
            feed += fresh; end = next.count < Self.page || fresh.isEmpty
        } catch { if turn == feedTurn { moreFailed = true } }
    }
    func reloadMe() async { if let m = try? await get(SMe.self, "/social/me") { me = m } }

    /// Mon lien avec cette personne, d'après ma dernière liste. nil si elle n'est pas encore chargée.
    func rel(_ u: String) -> String? {
        guard let m = me else { return nil }
        func has(_ l: [SPerson]) -> Bool { l.contains { $0.u == u } }
        return has(m.friends) ? "friend" : has(m.out) ? "out" : has(m.incoming) ? "in" : has(m.following) ? "following" : "none"
    }
    /// Mise à jour discrète : amis, demandes et notifications. Le fil suit s'il y a un nouvel ami.
    func pulse() async {
        guard !AppMode.solo, loaded, me != nil, !pulsing else { return }
        pulsing = true; defer { pulsing = false }
        guard let m = try? await get(SMe.self, "/social/me"), let n = try? await get([SNotif].self, "/notifs") else { return }
        let had = Set(me?.friends.map(\.u) ?? []), now = Set(m.friends.map(\.u))
        withAnimation(V3Motion.pass) { me = m; notifs = n }
        if had != now { await refresh() }
    }
    /// Tant qu'une demande attend une réponse et que la page est ouverte, on regarde toutes les 15 secondes.
    func watch(_ waiting: @escaping () -> Bool) async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            if !Task.isCancelled, waiting(), UIApplication.shared.applicationState == .active { await pulse() }
        }
    }

    /// Action d'amitié ou d'abonnement, puis mise à jour de la liste.
    @discardableResult func act(_ a: String, _ u: String) async -> String? {
        do {
            let r = try await get(SRel.self, "/social/\(a)", "POST", ["u": u])
            Haptic.note(.success)
            await reloadMe(); return r.rel
        } catch { self.error = error.localizedDescription; return nil }
    }
    /// Ma réaction à une séance. Elle s'affiche dès le toucher, partout où la séance apparaît (fil, profil, page de la séance),
    /// puis le serveur confirme. S'il ne répond pas, on revient en arrière.
    func like(owner: String, id: String, on: Bool, count: Int) async {
        let key = owner + "/" + id
        guard liking.insert(key).inserted else { return }
        defer { liking.remove(key) }
        let before = reacts[key]
        reacts[key] = SMine(on: !on, count: max(0, count + (on ? -1 : 1)), at: Date())
        Haptic.hit(.medium)
        do {
            let r = try await get(SReact.self, "/social/like", "POST", ["owner": owner, "id": id])
            reacts[key] = SMine(on: r.liked, count: r.likes, at: Date())
            if let i = feed.firstIndex(where: { $0.key == key }) { feed[i].liked = r.liked; feed[i].likes = r.likes }
        } catch { reacts[key] = before; Haptic.note(.error) }
    }
    /// Le serveur peut renvoyer un ancien compte pendant une minute : ma réaction toute fraîche passe avant.
    func settle(_ keys: [String]) {
        for k in keys where !liking.contains(k) { if let m = reacts[k], Date().timeIntervalSince(m.at) > 90 { reacts[k] = nil } }
    }
    func savePrivacy(_ body: [String: Any]) async {
        do { _ = try await call("/social/privacy", "POST", body); await reloadMe() } catch { self.error = error.localizedDescription }
    }
    /// Lien de profil contenu dans le QR code (ou un lien partagé).
    nonisolated static func link(_ u: String) -> String { "https://nathfun.github.io/carnet-sport/?ami=\(u)" }
    nonisolated static func handle(from text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: t) {
            if url.scheme == "antares", url.host == "ami" { return url.pathComponents.dropFirst().first?.lowercased() }
            if let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "ami" })?.value { return q.lowercased() }
        }
        let h = t.lowercased().replacingOccurrences(of: "@", with: "")
        return h.range(of: "^[a-z0-9][a-z0-9_.-]{2,19}$", options: .regularExpression) != nil ? h : nil
    }
}

// MARK: - Petits éléments

/// Avatar d'une autre personne : initiale sur un dégradé propre à chacun.
struct SAvatar: View {
    let name: String
    var size: CGFloat = 40
    var u: String? = nil
    @ObservedObject private var s = Social.shared
    private static let pals: [[Color]] = [
        [Color(red: 1, green: 0.6, blue: 0.36), Color(red: 0.88, green: 0.27, blue: 0.16)],
        [Color(red: 0.54, green: 0.48, blue: 1), Color(red: 0.29, green: 0.23, blue: 0.84)],
        [Color(red: 0.24, green: 0.81, blue: 0.6), Color(red: 0.09, green: 0.54, blue: 0.4)],
        [Color(red: 1, green: 0.44, blue: 0.69), Color(red: 0.76, green: 0.21, blue: 0.48)],
        [Color(red: 0.36, green: 0.72, blue: 1), Color(red: 0.14, green: 0.41, blue: 0.79)],
    ]
    var body: some View {
        let i = abs(name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) % Self.pals.count
        ZStack {
            if let u, let img = s.avatars[u] { Image(uiImage: img).resizable().scaledToFill() }
            else {
                LinearGradient(colors: Self.pals[i], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(String(name.prefix(1)).uppercased()).font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(.white)
            }
        }.frame(width: size, height: size).clipShape(Circle())
        .v3Ring(u.map { s.pros.contains($0) } ?? false, size: size)
        .onAppear { if let u { s.loadAvatar(u) } }
    }
}

enum SFmt {
    static func ago(_ ms: Double) -> String {
        let d = Date(timeIntervalSince1970: ms / 1000), s = -d.timeIntervalSinceNow
        if s < 60 { return "À l'instant" }
        if s < 3600 { return "Il y a \(Int(s / 60)) min" }
        if s < 86400 && Calendar.current.isDateInToday(d) { return "Il y a \(Int(s / 3600)) h" }
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR")
        if Calendar.current.isDateInYesterday(d) { f.dateFormat = "HH:mm"; return "Hier, " + f.string(from: d) }
        f.dateFormat = s < 6 * 86400 ? "EEEE, HH:mm" : "d MMMM"; return f.string(from: d).capitalized
    }
    static func kg(_ v: Double?) -> String { guard let v else { return "?" }; return Fmt.num(v) }
    static func set(_ s: SSet) -> String {
        let r = Int(s.r ?? 0)
        return (s.kg ?? 0) > 0 ? "\(kg(s.kg))×\(r)" : "PDC×\(r)"
    }
    static func dur(_ a: SAct) -> String {
        guard let e = a.end, e > a.start else { return "—" }
        return Fmt.minutes(Int((e - a.start) / 60000))
    }
    static func gym(_ g: SGym?) -> String { guard let g else { return "" }; return g.club.isEmpty ? g.chain : "\(g.chain) · \(g.club)" }
}

/// Le bouton d'action à côté d'une personne, selon votre relation.
struct SRelButton: View {
    let u: String
    var rel: String?
    var vis: String?
    @ObservedObject private var s = Social.shared
    @State private var busy = false
    @State private var local: String?
    var body: some View {
        let known = s.rel(u), r = local ?? known ?? rel ?? "none"
        Group {
            switch r {
            case "friend": Menu { Button("Retirer de mes amis", role: .destructive) { run("remove") } } label: { label("Amis", filled: false) }
            case "out": Menu { Button("Annuler la demande", role: .destructive) { run("cancel") } } label: { label("Envoyée", filled: false) }
            case "in": Button { run("accept") } label: { label("Accepter", filled: true) }.buttonStyle(.plain)
            case "following": Menu { Button("Ne plus suivre", role: .destructive) { run("unfollow") }; Button("Demander en ami") { run("request") } } label: { label("Suivi", filled: false) }
            default:
                if vis == "public" { Button { run("follow") } label: { label("Suivre", filled: true) }.buttonStyle(.plain) }
                else { Button { run("request") } label: { label("Ajouter", filled: true) }.buttonStyle(.plain) }
            }
        }.disabled(busy).opacity(busy ? 0.5 : 1)
        // Quand l'autre accepte, « Envoyée » laisse la place à « Amis ».
        .onChange(of: known) { _, _ in local = nil }
    }
    func label(_ t: String, filled: Bool) -> some View {
        Text(t).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 34)
            .foregroundStyle(filled ? .white : V3C.ink)
            .background(filled ? AnyShapeStyle(V3C.accent) : AnyShapeStyle(V3C.fill), in: Capsule())
    }
    func run(_ a: String) { busy = true; Task { if let n = await Social.shared.act(a, u) { local = n }; busy = false } }
}

struct SPersonRow: View {
    let p: SPerson
    var sub: String = ""
    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(value: V3Route.person(p.u)) {
                HStack(spacing: 12) {
                    SAvatar(name: p.name, size: 38, u: p.u)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.name).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1)
                        Text(sub.isEmpty ? "@\(p.u)" : sub).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            SRelButton(u: p.u, rel: p.rel, vis: p.vis)
        }.padding(.horizontal, 16).frame(minHeight: 58)
    }
}

// MARK: - Fil d'actu (sous l'accueil)

struct SFeedSection: View {
    let d: V3
    @ObservedObject private var s = Social.shared
    @State private var filter = 0
    @State private var askGym = false
    @State private var opened: SOpened?
    @Namespace private var zoom
    /// Le serveur sait comparer dès qu'il donne l'identifiant des exercices.
    private var versus: Bool { s.feed.contains { $0.exos?.first?.i != nil } }
    private var shown: [SAct] {
        guard let m = s.me else { return s.feed }
        let fr = Set(m.friends.map(\.u)), fo = Set(m.following.map(\.u)), gy = Set(s.gymPeople.map(\.u))
        switch filter {
        case 1: return s.feed.filter { fr.contains($0.owner) }
        case 2: return s.feed.filter { gy.contains($0.owner) }
        case 3: return s.feed.filter { fo.contains($0.owner) }
        default: return s.feed
        }
    }
    var body: some View {
        if d.user.handle.isEmpty { EmptyView() } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Fil d'actu").font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                        filters
                    }
                    Spacer()
                    V3GlassGroup { HStack(spacing: 10) {
                        NavigationLink(value: V3Route.socFriends(0)) {
                            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                        }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Circle(), interactive: true).accessibilityLabel("Rechercher un athlète ou une salle")
                        NavigationLink(value: V3Route.socNotifs) {
                            Image(systemName: "bell").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                                .overlay(alignment: .topTrailing) { if s.fresh > 0 { Circle().fill(Color.red).frame(width: 10, height: 10).offset(x: -6, y: 6) } }
                        }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Circle(), interactive: true).accessibilityLabel(s.fresh > 0 ? "Notifications, \(s.fresh) nouvelles" : "Notifications")
                    } }
                }
                if let inc = s.me?.incoming, !inc.isEmpty {
                    V3Header(inc.count > 1 ? "\(inc.count) demandes d'ami" : "Une demande d'ami")
                    V3Group { ForEach(Array(inc.enumerated()), id: \.element.u) { i, p in if i > 0 { V3Divider(inset: 66) }; SRequestRow(p: p) } }
                }
                if !circle.isEmpty { friends }
                if let e = s.error, s.feed.isEmpty {
                    Text(e).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 20)
                } else if !s.loaded {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 30)
                } else if s.end || (s.me?.friends.isEmpty == true && s.me?.following.isEmpty == true), shown.filter({ $0.owner != d.user.handle }).isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "person.2.fill").font(.system(size: 30)).foregroundStyle(V3C.accentSoft)
                        Text(filter == 0 ? "Ajoute des amis pour voir leurs séances ici." : "Rien ici pour l'instant.").multilineTextAlignment(.center).foregroundStyle(.secondary)
                        NavigationLink(value: V3Route.socFriends(0)) { Label("Trouver des amis", systemImage: "person.badge.plus") }.buttonStyle(V3PrimaryStyle(height: 46))
                    }.padding(18).frame(maxWidth: .infinity).v3Card()
                }
                // Les cartes ne se dessinent qu'en arrivant à l'écran.
                LazyVStack(alignment: .leading, spacing: 14) {
                    let list = shown, near = list.dropLast(4).last?.key
                    ForEach(list, id: \.key) { a in
                        SFeedCard(a: a, mine: a.owner == d.user.handle, open: sZooms ? { opened = SOpened(owner: a.owner, id: a.id) } : nil)
                            .sZoomFrom(a.key, zoom).onAppear { if a.key == near { Task { await s.more() } } }
                    }
                    if s.loaded, !s.feed.isEmpty { bottom(list.isEmpty) }
                }
            }
            .task { if !s.loaded { await s.refresh() } }
            .onChange(of: s.loaded, initial: true) { _, l in if l, s.me != nil, s.me?.privacy.gym == nil, !UserDefaults.standard.bool(forKey: "socGymAsked") { askGym = true } }
            .fullScreenCover(item: $opened) { SActCover(a: $0, ns: zoom) }
            .sheet(isPresented: $askGym) {
                SGymPicker(current: nil, onboarding: true) { g in
                    UserDefaults.standard.set(true, forKey: "socGymAsked")
                    if let g { Task { await s.savePrivacy(["gym": ["chain": g.chain, "club": g.club]]); await s.refresh() } }
                }
            }
        }
    }
}

extension SFeedSection {
    /// Le filtre tient dans un menu : on lit d'abord les séances, pas les réglages.
    static var kinds: [(String, String)] { [("Tout le monde", "globe.europe.africa"), ("Amis", "person.2"), ("Ma salle", "building.2"), ("Abonnements", "star")] }
    var filters: some View {
        Menu {
            Picker("Afficher", selection: Binding(get: { filter }, set: { v in Haptic.select(); withAnimation(V3Motion.pass) { filter = v } })) {
                ForEach(Array(Self.kinds.enumerated()), id: \.offset) { i, k in Label(k.0, systemImage: k.1).tag(i) }
            }
        } label: {
            HStack(spacing: 4) { Text(Self.kinds[filter].0); Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold)) }
                .font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minHeight: 30).contentShape(Rectangle())
        }.accessibilityLabel("Afficher : \(Self.kinds[filter].0)")
    }

    struct Mate: Identifiable { let u, name: String; let last: SAct?; var id: String { u } }
    /// Amis et abonnements, les derniers entraînés d'abord.
    var circle: [Mate] {
        guard let m = s.me else { return [] }
        var seen = Set<String>()
        return (m.friends + m.following).filter { seen.insert($0.u).inserted }
            .map { p in Mate(u: p.u, name: p.name, last: s.feed.first { $0.owner == p.u }) }
            .sorted { ($0.last?.start ?? 0, $1.name) > ($1.last?.start ?? 0, $0.name) }
    }
    /// Un anneau autour de ceux qui se sont entraînés depuis hier : le toucher ouvre leur séance.
    var friends: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(circle.prefix(30)) { p in
                    let hot = p.last.flatMap { a in Date().timeIntervalSince1970 * 1000 - a.start < 36 * 3_600_000 ? a : nil }
                    NavigationLink(value: hot.map { V3Route.socAct($0.owner, $0.id) } ?? V3Route.person(p.u)) {
                        VStack(spacing: 6) {
                            SAvatar(name: p.name, size: 56, u: p.u).padding(4)
                                .overlay { Circle().strokeBorder(hot == nil ? AnyShapeStyle(V3C.ink.opacity(0.14)) : AnyShapeStyle(V3C.accentGradient), lineWidth: hot == nil ? 1 : 2.5) }
                                .overlay(alignment: .bottomTrailing) {
                                    if let hot { V3Glyph(Fmt.emoji(hot.kind), size: 11).frame(width: 24, height: 24).background(V3C.sheet, in: Circle()) }
                                }
                            Text(p.name.split(separator: " ").first.map(String.init) ?? p.name).font(.caption.weight(.medium)).foregroundStyle(hot == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(V3C.ink)).lineLimit(1)
                        }.frame(width: 68)
                    }.buttonStyle(V3PressStyle()).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                        .accessibilityLabel(hot == nil ? "Profil de \(p.name)" : "\(p.name), dernière séance : \(hot?.name ?? "")")
                }
                if versus {
                    NavigationLink(value: V3Route.versus("", "")) {
                        VStack(spacing: 6) {
                            Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 20, weight: .semibold)).foregroundStyle(V3C.accentSoft).frame(width: 56, height: 56).background(V3C.fill, in: Circle()).padding(4)
                            Text("Comparer").font(.caption.weight(.medium)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                        }.frame(width: 68)
                    }.buttonStyle(V3PressStyle()).accessibilityLabel("Se comparer entre amis")
                }
                NavigationLink(value: V3Route.socFriends(0)) {
                    VStack(spacing: 6) {
                        Image(systemName: "person.badge.plus").font(.system(size: 20, weight: .semibold)).foregroundStyle(V3C.accentSoft).frame(width: 56, height: 56).background(V3C.fill, in: Circle()).padding(4)
                        Text("Ajouter").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    }.frame(width: 68)
                }.buttonStyle(V3PressStyle()).accessibilityLabel("Ajouter des amis")
            }.padding(.horizontal, 16)
        }.scrollIndicators(.hidden).padding(.horizontal, -16)
    }
    /// Bas du fil : la suite arrive toute seule, puis une vraie fin.
    @ViewBuilder func bottom(_ empty: Bool) -> some View {
        if s.moreFailed {
            Button { Haptic.select(); Task { await s.more() } } label: { Label("Pas de connexion. Réessayer", systemImage: "arrow.clockwise").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 48) }
                .buttonStyle(.plain).foregroundStyle(V3C.accentSoft)
        } else if !s.end {
            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 16).task(id: s.feed.count) { await s.more() }
        } else if !empty {
            VStack(spacing: 4) {
                Image(systemName: "checkmark.circle").font(.system(size: 24)).foregroundStyle(V3C.accentSoft)
                Text("Tu es à jour").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
            }.frame(maxWidth: .infinity).padding(.vertical, 18).accessibilityElement(children: .combine)
        }
    }
}

/// Les chiffres d'une séance partagée : l'effort d'abord, le reste à côté.
struct SActFigures: View {
    let a: SAct
    var size: CGFloat = 40
    var body: some View {
        if a.kind == "gym" {
            let sets = (value: "\(a.nsets ?? 0)", label: "séries"), time = (value: SFmt.dur(a), label: "durée")
            if let v = a.vol, v > 0 { V3Figures(main: (Fmt.tons(Int(v)), "soulevés"), others: [sets, time], size: size) }
            else { V3Figures(main: ("\(a.nsets ?? 0)", "séries"), others: [time], size: size) }
        } else {
            V3Figures(main: (Fmt.num(a.km ?? 0, 1) + " km", a.kind == "bike" ? "à vélo" : "parcourus"), others: more, size: size)
        }
    }
    private var more: [(value: String, label: String)] {
        var l: [(value: String, label: String)] = []
        if let sec = a.sec, sec > 0 {
            l.append((Fmt.minutes(Int(sec / 60)), "durée"))
            if let km = a.km, km > 0 { l.append(a.kind == "bike" ? (Fmt.num(km / sec * 3600, 1) + " km/h", "vitesse") : (V3Unit.text(sec / km, "pace"), "allure")) }
        }
        if let e = a.elev, e > 0, l.count < 2 || a.kind == "bike" { l.append(("\(Int(e)) m", "dénivelé")) }
        return l
    }
}

struct SFeedCard: View {
    let a: SAct
    var mine = false
    /// Ouvre la séance depuis la place exacte de la carte. Sans ça, la page glisse comme les autres.
    var open: (() -> Void)?
    @ObservedObject private var s = Social.shared
    @State private var talk = false
    @State private var loading = false
    private var said: Int { s.talks[a.key]?.count ?? a.comments ?? 0 }
    private var on: Bool { s.reacts[a.key]?.on ?? (a.liked == true) }
    private var count: Int { s.reacts[a.key]?.count ?? a.likes ?? 0 }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let open { Button { Haptic.hit(.light); open() } label: { content.contentShape(Rectangle()) }.buttonStyle(V3PressStyle()) }
            else { NavigationLink(value: V3Route.socAct(a.owner, a.id)) { content.contentShape(Rectangle()) }.buttonStyle(V3PressStyle()) }
            HStack(spacing: 8) {
                Button { Task { await s.like(owner: a.owner, id: a.id, on: on, count: count) } } label: {
                    SClap(on: on, count: count).padding(.horizontal, 16).frame(height: 44)
                        .background(on ? AnyShapeStyle(V3C.accent.opacity(0.22)) : AnyShapeStyle(V3C.fill), in: Capsule()).animation(V3Motion.touch, value: on)
                }.buttonStyle(.plain).disabled(mine).accessibilityLabel(on ? "Retirer ma réaction" : "Réagir").accessibilityValue("\(count) réaction\(count > 1 ? "s" : "")")
                Button(action: unfold) {
                    HStack(spacing: 7) { Image(systemName: talk ? "bubble.left.fill" : "bubble.left").contentTransition(.symbolEffect(.replace)); Text(said > 0 ? "\(said)" : "Commenter").monospacedDigit().contentTransition(.numericText()) }
                        .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(height: 44).foregroundStyle(V3C.ink).background(V3C.fill, in: Capsule()).opacity(loading ? 0.55 : 1)
                }.buttonStyle(V3PressStyle()).disabled(loading).accessibilityLabel("\(said) commentaire\(said > 1 ? "s" : "")").accessibilityHint(talk ? "Replie les commentaires" : "Déplie les commentaires")
                Spacer()
            }
            if talk { SInlineTalk(a: a, me: V3Store.shared.data?.user.handle ?? "").transition(.opacity.combined(with: .offset(y: -14))) }
        }.padding(18).clipped().v3Card()
    }
    /// Les commentaires sont lus d'abord, puis la carte s'ouvre d'un seul geste, à la bonne hauteur.
    private func unfold() {
        Haptic.select()
        if talk { withAnimation(V3Motion.pass) { talk = false }; return }
        guard said > 0 else { withAnimation(V3Motion.pass) { talk = true }; return }
        withAnimation(V3Motion.touch) { loading = true }
        Task { @MainActor in
            let ok = await s.loadTalk(a.owner, a.id)
            withAnimation(V3Motion.pass) { loading = false; talk = ok || s.talks[a.key] != nil }
            if !talk { Haptic.note(.error) }
        }
    }
    @ViewBuilder var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if mine { V3Avatar(name: a.ownerName ?? a.owner, size: 40) } else { SAvatar(name: a.ownerName ?? a.owner, size: 40, u: a.owner) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(mine ? "Toi" : (a.ownerName ?? a.owner)).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink)
                    Text(SFmt.ago(a.start)).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                V3Badge(Fmt.emoji(a.kind))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(a.name.isEmpty ? "Séance" : a.name).font(.title2.weight(.bold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                if let t = a.txt, !t.isEmpty { Text(t).font(.callout).foregroundStyle(V3C.ink.opacity(0.9)).lineLimit(4).multilineTextAlignment(.leading) }
            }
            if let ph = a.ph, !ph.isEmpty { SPhotoStrip(u: a.owner, ids: ph, tap: false) }
            SActFigures(a: a)
            if a.kind == "gym", let n = a.nex, n > 0 {
                V3Barbell(loads: Array(repeating: 1, count: min(n, 12)), height: 58).padding(.horizontal, -6).accessibilityHidden(true)
            }
            if let p = a.prs, !p.isEmpty {
                Label(p.count == 1 ? "Record : \(p[0])" : "\(p.count) records : \(p.prefix(2).joined(separator: ", "))", systemImage: "trophy.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(V3C.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous)).lineLimit(1)
            }
            if let ex = a.exos, !ex.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(ex.prefix(3).enumerated()), id: \.offset) { _, e in exoRow(e) }
                    if ex.count > 3 { Text("Et \(ex.count - 3) autre\(ex.count - 3 > 1 ? "s" : "") exercice\(ex.count - 3 > 1 ? "s" : "")").font(.subheadline).foregroundStyle(.secondary) }
                }
            }
        }.foregroundStyle(V3C.ink)
    }
    /// L'exercice et sa meilleure série ; toutes les séries juste dessous, en discret.
    func exoRow(_ e: SExo) -> some View {
        let sets = e.s ?? []
        let top = sets.max { ($0.kg ?? 0, $0.r ?? 0) < ($1.kg ?? 0, $1.r ?? 0) }
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(e.n).font(.subheadline.weight(.semibold))
                    if a.prs?.contains(e.n) == true { Image(systemName: "trophy.fill").font(.caption).foregroundStyle(.yellow).accessibilityLabel("Record") }
                }
                Text(sets.isEmpty ? "\(e.sets ?? 0) série\((e.sets ?? 0) > 1 ? "s" : "")" : sets.map(SFmt.set).joined(separator: "  ")).font(.footnote).monospacedDigit().foregroundStyle(.secondary)
            }.lineLimit(1)
            Spacer(minLength: 6)
            if let top { Text((top.kg ?? 0) > 0 ? "\(SFmt.kg(top.kg)) kg" : "\(Int(top.r ?? 0)) rép.").v3Rounded(17, .bold).fixedSize() }
        }.accessibilityElement(children: .combine)
    }
}

/// Retour à la ligne automatique.
struct SFlow: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320; var x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0
        for v in subviews { let s = v.sizeThatFits(.unspecified); if x + s.width > w, x > 0 { x = 0; y += h + spacing; h = 0 }; x += s.width + spacing; h = max(h, s.height) }
        return CGSize(width: w, height: y + h)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, h: CGFloat = 0
        for v in subviews { let s = v.sizeThatFits(.unspecified); if x + s.width > b.maxX, x > b.minX { x = b.minX; y += h + spacing; h = 0 }; v.place(at: CGPoint(x: x, y: y), proposal: .unspecified); x += s.width + spacing; h = max(h, s.height) }
    }
}

// MARK: - Détail d'une séance d'un ami

struct SActPage: View {
    let owner: String
    let id: String
    @ObservedObject private var store = V3Store.shared
    @ObservedObject private var social = Social.shared
    @State private var det: SActDetail?
    @State private var err: String?
    @State private var to: SComment?
    @State private var writing = false
    @State private var redo = false
    @State private var card = false
    @State private var report: SReportTarget?
    @State private var mineEdit = false
    @Environment(\.v3Cover) private var cover
    @FocusState private var focus: Bool
    private var me: String { store.data?.user.handle ?? "" }
    private func talk(_ det: SActDetail) -> [SComment] { social.talks[det.act.key] ?? det.comments }
    private func canRedo(_ a: SAct) -> Bool { a.kind == "gym" && a.owner != me && !(a.exos ?? []).isEmpty }
    private func on(_ det: SActDetail) -> Bool { social.reacts[det.act.key]?.on ?? det.liked }
    private func count(_ det: SActDetail) -> Int { social.reacts[det.act.key]?.count ?? det.likes.count }
    /// Les prénoms viennent du serveur ; le mien suit ma réaction sans attendre.
    private func names(_ det: SActDetail) -> [String] {
        var l = det.likes
        let mine = store.data?.user.name ?? "Toi"
        if on(det), !det.liked { l.append(mine) }
        if !on(det), det.liked, let i = l.lastIndex(of: mine) { l.remove(at: i) }
        return l
    }
    var body: some View {
        V3DetailStage(title: det?.act.name ?? "Séance") {
            if let a = det?.act {
                VStack(alignment: .leading, spacing: 18) {
                    NavigationLink(value: V3Route.person(a.owner)) {
                        HStack(spacing: 12) {
                            if a.owner == me { V3Avatar(name: a.ownerName ?? a.owner, size: 44) } else { SAvatar(name: a.ownerName ?? a.owner, size: 44, u: a.owner) }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(a.owner == me ? "Toi" : (a.ownerName ?? a.owner)).font(.headline)
                                Text(SFmt.ago(a.start)).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.75))
                            }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityHint("Ouvre le profil")
                    Text(a.name.isEmpty ? "Séance" : a.name).font(.largeTitle.weight(.heavy)).tracking(-0.6).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    SActFigures(a: a, size: 52)
                    if a.kind == "gym", let n = a.nex, n > 0 { V3Barbell(loads: Array(repeating: 1, count: min(n, 12)), height: 96).padding(.horizontal, -14).accessibilityLabel("\(n) exercices") }
                }
            }
        } panel: {
            if let det {
                let a = det.act
                if let t = a.txt, !t.isEmpty { Text(t).font(.body).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
                if let ph = a.ph, !ph.isEmpty { SPhotoStrip(u: a.owner, ids: ph) }
                if a.owner == me {
                    Button { mineEdit = true } label: { Label((a.txt ?? "").isEmpty && (a.ph ?? []).isEmpty ? "Ajouter des photos et un texte" : "Modifier ma publication", systemImage: "camera").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 46) }
                        .buttonStyle(.plain).foregroundStyle(V3C.accentSoft).background(V3C.fill, in: Capsule())
                    if a.kind == "gym" {
                        Button { card = true } label: { Label("Partager une carte", systemImage: "square.and.arrow.up").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 46) }
                            .buttonStyle(.plain).foregroundStyle(V3C.accentSoft).background(V3C.fill, in: Capsule())
                        V3StravaLine(id: a.id)
                    }
                }
                if let f = a.feel, !f.isEmpty { Text("« \(f) »").foregroundStyle(.secondary) }
                if let p = a.prs, !p.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "trophy.fill").font(.system(size: 26)).foregroundStyle(V3C.accentSoft)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.count > 1 ? "\(p.count) nouveaux records" : "Nouveau record").font(.headline)
                            Text(p.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(16).background(LinearGradient(colors: [V3C.accent.opacity(0.28), V3C.card], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                }
                if let ex = a.exos, !ex.isEmpty {
                    V3Group {
                        ForEach(Array(ex.enumerated()), id: \.offset) { i, e in
                            if i > 0 { V3Divider() }
                            if let k = e.i, !k.isEmpty, a.owner != me, (e.s ?? []).contains(where: { ($0.kg ?? 0) > 0 }) {
                                NavigationLink(value: V3Route.versus(a.owner, k)) { exoRow(e, true) }.buttonStyle(V3PressStyle()).accessibilityHint("Se comparer sur cet exercice")
                            } else { exoRow(e, false) }
                        }
                    }
                }
                let said = talk(det)
                V3Header("\(count(det)) réaction\(count(det) > 1 ? "s" : "") · \(said.count) commentaire\(said.count > 1 ? "s" : "")")
                if !names(det).isEmpty { Text(symbol: "hands.clap.fill", names(det).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 16) }
                if !said.isEmpty { STalkList(owner: owner, id: id, me: me, comments: said) { write($0) }.padding(16).v3Card() }
            } else if let err {
                Text(err).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 40)
            } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
        }
        .v3BottomBar(bar)
        .task { await load() }
        .toolbar {
            if owner != me, let a = det?.act {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { report = SReportTarget(u: a.owner, name: a.ownerName ?? a.owner, type: "act", owner: a.owner, id: a.id, cid: "") } label: { Image(systemName: "flag") }.accessibilityLabel("Signaler cette séance")
                }
            }
        }
        .sheet(item: $report) { SReportSheet(t: $0) }
        .sheet(isPresented: $mineEdit, onDismiss: { Task { try? await Task.sleep(nanoseconds: 3_500_000_000); await load() } }) {
            if let a = det?.act { SActEditor(id: a.id, name: a.name, pub: ActPub(txt: a.txt ?? "", ph: a.ph ?? []), hide: false) }
        }
        .sheet(isPresented: $redo) { if let a = det?.act { SRedoSheet(a: a, start: begin) } }
        .sheet(isPresented: $card) { SShareCards(id: id) }
    }
    /// La feuille se referme, puis la page ouverte depuis le fil, puis la séance démarre.
    private func begin(_ sid: String) {
        let close = cover
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            if let close { close(); try? await Task.sleep(nanoseconds: 550_000_000) }
            PhoneUI.shared.command("start", sid)
        }
    }
    private func write(_ c: SComment? = nil) {
        withAnimation(V3Motion.pass) { to = c; writing = true }
        // Le champ doit exister avant de recevoir le clavier.
        Task { @MainActor in try? await Task.sleep(nanoseconds: 60_000_000); focus = true }
    }
    /// L'exercice, toutes ses séries dessous, et la meilleure charge à droite.
    private func exoRow(_ e: SExo, _ link: Bool) -> some View {
        let sets = e.s ?? [], top = sets.max { ($0.kg ?? 0, $0.r ?? 0) < ($1.kg ?? 0, $1.r ?? 0) }
        let n = e.sets ?? 0, all = sets.map { SFmt.set($0) + ($0.t == "d" ? " (dégressive)" : "") }.joined(separator: "   ")
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(e.n).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                    if det?.act.prs?.contains(e.n) == true { Image(systemName: "trophy.fill").font(.caption).foregroundStyle(.yellow).accessibilityLabel("Record") }
                }
                Text(sets.isEmpty ? "\(n) série\(n > 1 ? "s" : "")" : all)
                    .font(.subheadline).monospacedDigit().foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if let top, (top.kg ?? 0) > 0 { Text("\(SFmt.kg(top.kg)) kg").v3Rounded(18, .bold).fixedSize() }
            if link { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
        }.foregroundStyle(V3C.ink).padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 62).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    /// Réagir, commenter et refaire restent sous le pouce, même en bas d'une longue séance.
    @ViewBuilder private var bar: some View {
        if let det {
            V3GlassGroup { HStack(alignment: .bottom, spacing: 10) {
                if owner != me {
                    Button { Task { await social.like(owner: owner, id: id, on: on(det), count: count(det)) } } label: {
                        SClap(on: on(det), count: count(det)).padding(.horizontal, 16).frame(height: 50)
                    }.buttonStyle(.plain).v3Glass(Capsule(), tint: on(det) ? V3C.accent.opacity(0.3) : nil, interactive: true).accessibilityLabel(on(det) ? "Retirer ma réaction" : "Réagir").accessibilityValue("\(count(det)) réactions")
                }
                if canRedo(det.act) && !writing {
                    V3RoundButton(symbol: "bubble.left", size: 50, tint: V3C.ink) { Haptic.select(); write() }.accessibilityLabel("Commenter").transition(.opacity)
                    Button("Refaire cette séance") { Haptic.hit(.light); redo = true }.buttonStyle(V3PrimaryStyle(height: 50)).transition(.opacity)
                } else {
                    STalkField(owner: owner, id: id, to: $to, glass: true, focus: $focus) { withAnimation(V3Motion.pass) { to = nil; writing = false } }.transition(.opacity)
                }
            } }.padding(.horizontal, 16).padding(.vertical, 8).foregroundStyle(V3C.ink)
        }
    }
    func load() async {
        do {
            let d = try await Social.shared.get(SActDetail.self, "/social/act/\(owner)/\(id)")
            social.settle([d.act.key]); social.keep(owner, id, d.comments); det = d
        } catch { err = error.localizedDescription }
    }
}

// MARK: - Mon profil (bouton avatar de l'accueil)

struct SMyProfilePage: View {
    let d: V3
    @ObservedObject private var s = Social.shared
    @State private var mine: SProfile?
    @State private var edit = false
    @State private var scan = false
    var body: some View {
        V3DetailStage(title: "Mon profil") {
            VStack(spacing: 18) {
                VStack(spacing: 6) {
                    V3AvatarEditor(name: d.user.name, size: 104)
                    Text(d.user.name).font(.largeTitle.weight(.heavy)).tracking(-0.6).accessibilityAddTraits(.isHeader)
                    Text(["@" + d.user.handle, SFmt.gym(s.me?.privacy.gym)].filter { !$0.isEmpty && $0 != "@" }.joined(separator: " · ")).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.75))
                    if let b = s.me?.privacy.bio, !b.isEmpty { Text(b).padding(.top, 2) }
                }.multilineTextAlignment(.center)
                HStack(spacing: 0) {
                    count(s.me?.friends.count ?? 0, "amis", 0)
                    count(s.me?.followers.count ?? 0, "abonnés", 1)
                    count(s.me?.following.count ?? 0, "abonnements", 2)
                }
                HStack(spacing: 10) {
                    NavigationLink(value: V3Route.socFriends(0)) { Label("Ajouter des amis", systemImage: "person.badge.plus") }.buttonStyle(V3SceneButton())
                    V3RoundButton(symbol: "pencil", size: 56, tint: V3C.ink) { edit = true }.accessibilityLabel("Modifier mon profil")
                }
            }.frame(maxWidth: .infinity)
        } panel: {
            if let inc = s.me?.incoming, !inc.isEmpty {
                V3Header("Demandes · \(inc.count)")
                V3Group { ForEach(Array(inc.enumerated()), id: \.element.u) { i, p in if i > 0 { V3Divider(inset: 66) }; SRequestRow(p: p) } }
            }
            V3Header("Ma carte athlète")
            V3AthleteCard(d: d)
            HStack(spacing: 10) {
                Button { scan = true } label: { Label("Scanner un code", systemImage: "qrcode.viewfinder") }.buttonStyle(V3PrimaryStyle(height: 46))
                ShareLink(item: URL(string: Social.link(d.user.handle))!, message: Text("Ajoute-moi sur \(AppMode.name)")) {
                    Label("Partager", systemImage: "square.and.arrow.up").font(.body.weight(.semibold)).padding(.horizontal, 18).frame(height: 46)
                }.foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
            }
            Text("Touche ta carte pour la retourner : ton QR code est au dos.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
            if let acts = mine?.acts, !acts.isEmpty {
                V3Header("Mes publications")
                V3Group {
                    ForEach(Array(acts.prefix(6).enumerated()), id: \.element.key) { i, a in
                        if i > 0 { V3Divider() }
                        NavigationLink(value: V3Route.socAct(a.owner, a.id)) {
                            V3Row(leading: V3Badge(Fmt.emoji(a.kind)), title: a.name,
                                  subtitle: "\(SFmt.ago(a.start)) · \(a.likes ?? 0) réaction\((a.likes ?? 0) > 1 ? "s" : "") · \(a.comments ?? 0) commentaire\((a.comments ?? 0) > 1 ? "s" : "")")
                        }.buttonStyle(V3PressStyle())
                    }
                }
            }
            V3Group {
                NavigationLink(value: V3Route.socPrivacy) {
                    V3Row(leading: icon("lock.fill", .indigo), title: "Confidentialité", trailing: visName(s.me?.privacy.vis))
                }.buttonStyle(V3PressStyle())
                V3Divider(inset: 58)
                NavigationLink(value: V3Route.settings) { V3Row(leading: icon("gearshape.fill", .gray), title: "Réglages de l'app") }.buttonStyle(V3PressStyle())
            }
        }
        .task { await s.reloadMe(); mine = try? await s.get(SProfile.self, "/social/profile/\(d.user.handle)") }
        .refreshable { await s.refresh(); mine = try? await s.get(SProfile.self, "/social/profile/\(d.user.handle)") }
        .sheet(isPresented: $edit) { SEditProfile() }
        .sheet(isPresented: $scan) { SScanSheet() }
    }
    func count(_ n: Int, _ l: String, _ tab: Int) -> some View {
        NavigationLink(value: V3Route.socFriends(tab)) {
            VStack(spacing: 0) { Text("\(n)").v3Rounded(26, .bold); Text(l).font(.footnote).foregroundStyle(V3C.ink.opacity(0.75)) }.frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(V3C.ink)
    }
    func icon(_ n: String, _ c: Color) -> some View {
        Image(systemName: n).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 30, height: 30).background(c, in: RoundedRectangle(cornerRadius: 8))
    }
}
func visName(_ v: String?) -> String { v == "public" ? "Tout le monde" : v == "private" ? "Personne" : "Amis" }

struct SRequestRow: View {
    let p: SPerson
    @State private var busy = false
    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(value: V3Route.person(p.u)) {
                HStack(spacing: 12) {
                    SAvatar(name: p.name, size: 38, u: p.u)
                    VStack(alignment: .leading, spacing: 1) { Text(p.name).font(.callout.weight(.semibold)); Text("@\(p.u) · veut être ton ami").font(.footnote).foregroundStyle(.secondary) }
                    Spacer(minLength: 4)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).foregroundStyle(V3C.ink)
            Button { run("accept") } label: { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 36, height: 36).background(V3C.accent, in: Circle()) }
                .buttonStyle(.plain).accessibilityLabel("Accepter")
            Button { run("decline") } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(V3C.ink).frame(width: 36, height: 36).background(V3C.fill, in: Circle()) }
                .buttonStyle(.plain).accessibilityLabel("Refuser")
        }.padding(.horizontal, 16).frame(minHeight: 58).disabled(busy).opacity(busy ? 0.5 : 1)
    }
    func run(_ a: String) { busy = true; Task { await Social.shared.act(a, p.u); busy = false } }
}

struct SEditProfile: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var s = Social.shared
    @State private var bio = ""
    @State private var gym: SGym?
    @State private var pick = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Bio") { TextField("Quelques mots sur toi", text: $bio, axis: .vertical).lineLimit(2...4) }
                Section("Ma salle") {
                    Button { pick = true } label: { HStack { Text(gym.map { SFmt.gym($0) } ?? "Choisir ma salle"); Spacer(); Image(systemName: "chevron.right").foregroundStyle(.tertiary) } }
                    if gym != nil { Button("Retirer ma salle", role: .destructive) { gym = nil } }
                }
            }
            .scrollContentBackground(.hidden).background(V3Background())
            .navigationTitle("Modifier mon profil").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        let g: Any = gym.map { g -> Any in ["chain": g.chain, "club": g.club] } ?? NSNull()
                        Task { await s.savePrivacy(["bio": String(bio.prefix(160)), "gym": g]); dismiss() }
                    }.bold()
                }
            }
            .sheet(isPresented: $pick) { SGymPicker(current: gym, onboarding: false) { if let g = $0 { gym = g } } }
        }
        .onAppear { bio = s.me?.privacy.bio ?? ""; gym = s.me?.privacy.gym }
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Choisir sa salle (création du compte, profil)

struct SGymPicker: View {
    let current: SGym?
    let onboarding: Bool
    /// Réglage du matériel seulement : rien n'est publié sur le profil.
    var local = false
    let done: (SGym?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var chain = ""
    @State private var club = ""
    @State private var custom = ""
    @State private var q = ""
    /// 0 : en salle, 1 : à la maison.
    @State private var place = 0
    @State private var house: SalleHouse?
    @State private var busy = false
    @State private var error = ""
    static let chains = ["On Air", "Basic-Fit", "Fitness Park", "Keep Cool", "L'Orange Bleue", "Neoness", "Magic Form", "CMG Sports Club", "Episod", "Salle de mon école", "Salle indépendante"]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    V3Segment(options: ["En salle", "À la maison"], selected: $place)
                    if place == 1 { home } else { gym }
                    if place == 1, !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
                }.padding(16).padding(.bottom, 30)
            }
            .background(V3Background())
            .navigationTitle("Où t'entraînes-tu ?").navigationBarTitleDisplayMode(.large)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Button("Continuer", action: finish)
                        .buttonStyle(V3PrimaryStyle(height: 52)).disabled(!ready).opacity(ready ? 1 : 0.5)
                    if onboarding { Button("Passer cette étape") { done(nil); dismiss() }.foregroundStyle(.secondary) }
                }.padding(.horizontal, 16).padding(.bottom, 8)
            }
            .toolbar { if !onboarding { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } } }
        }
        .onAppear { if current?.chain == "Chez moi" { place = 1 } else { chain = current?.chain ?? ""; club = current?.club ?? "" } }
        .task {
            guard house == nil else { return }
            house = await Nut.shared.get(SalleHouse.self, "sallehouse")
            if current == nil, house?.home == true { place = 1 }
            if house == nil { error = "La liste du matériel n'a pas pu s'ouvrir. Ferme cette page et réessaie." }
        }
        .interactiveDismissDisabled(onboarding)
    }
    private var ready: Bool { !busy && (place == 1 ? house != nil : !chain.isEmpty) }
    @ViewBuilder private var gym: some View {
        Text(local ? "Les exercices s'adapteront au matériel. Ce réglage reste privé." : "Pour retrouver les gens de ta salle et adapter les exercices à son matériel. Tu pourras changer plus tard.")
            .foregroundStyle(.secondary)
        HStack(spacing: 8) { Image(systemName: "magnifyingglass"); TextField("Chercher une chaîne", text: $q) }
            .padding(.horizontal, 14).frame(height: 42).v3Glass(Capsule(), interactive: true)
        V3Group {
            let list = Self.chains.filter { q.isEmpty || $0.localizedCaseInsensitiveContains(q) }
            ForEach(Array(list.enumerated()), id: \.element) { i, c in
                if i > 0 { V3Divider() }
                Button { chain = c; Haptic.select() } label: {
                    HStack { Text(c).foregroundStyle(V3C.ink); Spacer(); if chain == c { Image(systemName: "checkmark").font(.body.weight(.bold)).foregroundStyle(V3C.accent) } }
                        .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            if list.isEmpty, !q.isEmpty {
                Button { chain = q } label: { HStack { Text("Utiliser « \(q) »").foregroundStyle(V3C.accentSoft); Spacer() }.padding(.horizontal, 16).frame(minHeight: 50) }.buttonStyle(.plain)
            }
        }
        if !chain.isEmpty {
            V3Header("Club")
            TextField("Ville ou nom du club (ex. Bordeaux Bastide)", text: $club)
                .padding(.horizontal, 16).frame(height: 50).v3Card()
        }
        Text("Les noms de salles servent seulement à te situer. L'app n'est liée à aucune de ces enseignes.").font(.caption).foregroundStyle(.tertiary)
    }
    /// Chez soi : on coche ce qu'on a. Ne rien cocher est une vraie réponse.
    @ViewBuilder private var home: some View {
        Text("Coche ce que tu as. Les exercices, tes programmes et Braizy s'y adapteront. Ce réglage reste privé.").foregroundStyle(.secondary)
        if let h = house {
            V3KitList(groups: h.groups) { k, on in
                for a in h.groups.indices { for b in h.groups[a].items.indices where h.groups[a].items[b].k == k { house?.groups[a].items[b].on = on } }
            }
            Text("Tu n'as rien de tout ça ? Continue sans rien cocher : tout se fera au poids du corps.").font(.footnote).foregroundStyle(.secondary)
        } else if error.isEmpty { ProgressView().frame(maxWidth: .infinity, minHeight: 160) }
    }
    func finish() {
        guard place == 1 else {
            let g = SGym(chain: chain, club: club.trimmingCharacters(in: .whitespaces))
            if !local { Task { await Nut.shared.act("salleset", ["chain": g.chain, "club": g.club]) } }
            done(g); dismiss(); return
        }
        let kit = (house?.groups ?? []).flatMap(\.items).filter(\.on).map(\.k)
        busy = true; error = ""
        Task {
            // « Chez moi » règle le matériel, mais n'est jamais publié comme une salle
            if await Nut.shared.act("salleset", ["chain": "Chez moi", "club": "", "kit": kit]) { done(nil); dismiss() }
            else { error = "Ton matériel n'a pas été enregistré. Réessaie." }
            busy = false
        }
    }
}

// MARK: - Amis, abonnés, abonnements, recherche, ma salle

struct SFriendsPage: View {
    @State var tab: Int
    @ObservedObject private var s = Social.shared
    @ObservedObject private var store = V3Store.shared
    @State private var q = ""
    @State private var results: [SPerson] = []
    @State private var scan = false
    @State private var invite: String?
    var body: some View {
        V3Page(title: "Amis") {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Pseudo ou nom", text: $q).textInputAutocapitalization(.never).autocorrectionDisabled()
                if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain) }
                Button { scan = true } label: { Image(systemName: "qrcode.viewfinder").font(.system(size: 19, weight: .semibold)) }.buttonStyle(.plain).foregroundStyle(V3C.accentSoft).accessibilityLabel("Scanner un QR code")
            }.padding(.horizontal, 14).frame(height: 44).v3Glass(Capsule(), interactive: true)
            if q.count >= 2 {
                V3Header("Résultats")
                if results.isEmpty { Text("Personne avec ce pseudo.").foregroundStyle(.secondary).padding(.horizontal, 16) }
                else { V3Group { ForEach(Array(results.enumerated()), id: \.element.u) { i, p in if i > 0 { V3Divider(inset: 66) }; SPersonRow(p: p) } } }
            } else {
                if let inc = s.me?.incoming, !inc.isEmpty {
                    V3Header("Demandes · \(inc.count)")
                    V3Group { ForEach(Array(inc.enumerated()), id: \.element.u) { i, p in if i > 0 { V3Divider(inset: 66) }; SRequestRow(p: p) } }
                }
                V3Segment(options: ["Amis · \(s.me?.friends.count ?? 0)", "Abonnés · \(s.me?.followers.count ?? 0)", "Suivis · \(s.me?.following.count ?? 0)"], selected: $tab)
                let list = tab == 0 ? (s.me?.friends ?? []) : tab == 1 ? (s.me?.followers ?? []) : (s.me?.following ?? [])
                if list.isEmpty {
                    Text(tab == 0 ? "Pas encore d'amis. Cherche un pseudo, scanne un QR code ou invite quelqu'un." : tab == 1 ? "Personne ne te suit encore. Seuls les profils publics peuvent être suivis." : "Tu ne suis personne pour l'instant.")
                        .foregroundStyle(.secondary).padding(.horizontal, 16)
                } else {
                    V3Group {
                        ForEach(Array(list.enumerated()), id: \.element.u) { i, p in
                            if i > 0 { V3Divider(inset: 66) }
                            SPersonRow(p: SPerson(u: p.u, name: p.name, rel: tab == 0 ? "friend" : tab == 2 ? "following" : rel(p.u), vis: nil))
                        }
                    }
                }
                if let g = s.me?.privacy.gym {
                    V3Header("Ma salle · \(SFmt.gym(g))")
                    let others = s.gymPeople.filter { $0.u != store.data?.user.handle }
                    if others.isEmpty { Text("Aucun ami ni profil public dans ta salle pour l'instant.").foregroundStyle(.secondary).padding(.horizontal, 16) }
                    else {
                        V3Group { ForEach(Array(others.enumerated()), id: \.element.u) { i, p in if i > 0 { V3Divider(inset: 66) }; SPersonRow(p: p, sub: p.vis == "public" ? "Profil public" : "Profil amis") } }
                    }
                    Text("Seuls tes amis et les profils publics apparaissent ici.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
                } else {
                    NavigationLink(value: V3Route.socPrivacy) {
                        V3Row(leading: Image(systemName: "mappin.circle.fill").font(.system(size: 26)).foregroundStyle(V3C.accent), title: "Indique ta salle", subtitle: "Pour retrouver les gens qui s'entraînent au même endroit")
                    }.buttonStyle(V3PressStyle()).v3Card()
                }
                if !AppMode.proches || store.data?.user.admin == true { V3Group {
                    Button { inviteLink() } label: {
                        V3Row(leading: Image(systemName: "square.and.arrow.up.circle.fill").font(.system(size: 28)).foregroundStyle(V3C.accent), title: AppMode.proches ? "Inviter un proche" : "Inviter un ami", subtitle: AppMode.proches ? "Un code pour créer un compte" : "Un lien d'invitation")
                    }.buttonStyle(V3PressStyle())
                } }
            }
        }
        .task(id: q) {
            guard q.count >= 2 else { results = []; return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
            results = (try? await s.get([SPerson].self, "/social/search?q=\(enc)")) ?? []
        }
        .task { await s.refresh(); await s.watch { s.me?.out.isEmpty == false } }
        .refreshable { await s.refresh() }
        .sheet(isPresented: $scan) { SScanSheet() }
        .sheet(item: Binding(get: { invite.map { IDBox(id: $0) } }, set: { invite = $0?.id })) { ActivitySheet(text: $0.id) }
        .onChange(of: store.acctRes?.n) { _, _ in if let r = store.acctRes, r.a == "invite", r.ok, let t = r.text { invite = t } }
    }
    func rel(_ u: String) -> String? {
        guard let m = s.me else { return nil }
        if m.friends.contains(where: { $0.u == u }) { return "friend" }
        if m.following.contains(where: { $0.u == u }) { return "following" }
        if m.out.contains(where: { $0.u == u }) { return "out" }
        return nil
    }
    func inviteLink() { PhoneUI.shared.command("acctx", "invite") }
}

// MARK: - Profil public d'une autre personne

struct SPersonPage: View {
    let u: String
    @ObservedObject private var store = V3Store.shared
    @ObservedObject private var soc = Social.shared
    @State private var p: SProfile?
    @State private var err: String?
    @State private var report: SReportTarget?
    @State private var askBlock = false
    var body: some View {
        V3DetailStage(title: p?.name ?? "Profil") {
            if let p, p.rel != "blocked" {
                VStack(spacing: 18) {
                    VStack(spacing: 6) {
                        if p.rel == "self" { V3Avatar(name: p.name, size: 104) } else { SAvatar(name: p.name, size: 104, u: p.u) }
                        Text(p.name).font(.largeTitle.weight(.heavy)).tracking(-0.6).accessibilityAddTraits(.isHeader)
                        Text(["@" + p.u, SFmt.gym(p.gym)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.75))
                        Label(visName(p.vis) == "Tout le monde" ? "Profil public" : visName(p.vis) == "Personne" ? "Profil privé" : "Profil réservé aux amis",
                              systemImage: p.vis == "public" ? "globe" : p.vis == "private" ? "lock.fill" : "person.2.fill").font(.footnote).foregroundStyle(V3C.ink.opacity(0.75))
                        if let b = p.bio, !b.isEmpty { Text(b).padding(.top, 2) }
                    }.multilineTextAlignment(.center)
                    HStack(spacing: 0) {
                        total(p.friends ?? 0, "amis"); total(p.followers ?? 0, "abonnés")
                        if let st = p.stats { total(st.n ?? 0, "séances") }
                    }
                    if p.rel != "self" { actions(p) }
                }.frame(maxWidth: .infinity)
            }
        } panel: {
            if let p, p.rel == "blocked" {
                VStack(spacing: 12) {
                    Image(systemName: "hand.raised.fill").font(.system(size: 34)).foregroundStyle(.secondary)
                    Text("Tu as bloqué \(p.name)").font(.title3.weight(.bold))
                    Text("Vous ne voyez plus vos profils, vos séances ni vos commentaires.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Débloquer") { go("unblock") }.buttonStyle(V3PrimaryStyle(height: 46))
                }.frame(maxWidth: .infinity).padding(24).v3Card()
            } else if let p {
                if p.visible == true {
                    if let st = p.stats {
                        V3Header("Ce mois-ci")
                        HStack(spacing: 10) {
                            V3Tile(emoji: "🏋️", value: "\(st.gym ?? 0)", label: (st.gym ?? 0) > 1 ? "séances" : "séance")
                            V3Tile(emoji: "🏃", value: Fmt.num(st.run ?? 0, 1), unit: " km", label: "course")
                            V3Tile(emoji: "🚴", value: Fmt.num(st.bike ?? 0, 0), unit: " km", label: "vélo")
                        }
                    }
                    let acts = p.acts ?? []
                    if !acts.isEmpty {
                        V3Header("Dernières séances")
                        ForEach(acts.prefix(10), id: \.key) { a in SFeedCard(a: a, mine: a.owner == store.data?.user.handle) }
                    }
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "lock.fill").font(.system(size: 28)).foregroundStyle(.secondary)
                        Text(p.vis == "private" ? "Ce profil est privé." : "Ajoute \(p.name) en ami pour voir ses séances.").multilineTextAlignment(.center).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(24).v3Card()
                }
            } else if let err { Text(err).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 40) }
            else { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
        }
        .toolbar {
            if let p, p.rel != "self", p.rel != "blocked" {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { report = SReportTarget(u: p.u, name: p.name, type: "user", owner: "", id: "", cid: "") } label: { Label("Signaler", systemImage: "flag") }
                        Button(role: .destructive) { askBlock = true } label: { Label("Bloquer", systemImage: "hand.raised") }
                    } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Options du profil")
                }
            }
        }
        .sheet(item: $report) { SReportSheet(t: $0) }
        .confirmationDialog("Bloquer \(p?.name ?? "")", isPresented: $askBlock, titleVisibility: .visible) {
            Button("Bloquer", role: .destructive) { go("block") }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Vous ne serez plus amis et vous ne verrez plus vos profils, séances et commentaires. Cette personne n'est pas prévenue.") }
        .task { await load(); await soc.watch { p?.rel == "out" } }
        .refreshable { await load() }
        // Le lien vient de changer (demande acceptée, par exemple) : la page suit, sans la rouvrir.
        .onChange(of: soc.rel(u)) { _, r in if let r, let now = p?.rel, now != r, now != "self", now != "blocked" { Task { await load() } } }
    }
    func load() async {
        do {
            let new = try await Social.shared.get(SProfile.self, "/social/profile/\(u)")
            withAnimation(p == nil ? nil : V3Motion.pass) { p = new }
        } catch { err = error.localizedDescription }
    }
    func total(_ n: Int, _ l: String) -> some View {
        VStack(spacing: 0) { Text("\(n)").v3Rounded(26, .bold); Text(l).font(.footnote).foregroundStyle(V3C.ink.opacity(0.75)) }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
    @ViewBuilder func actions(_ p: SProfile) -> some View {
        let r = p.rel ?? "none"
        HStack(spacing: 10) {
            if p.vis == "public" && r != "friend" {
                if r == "following" { pill("Suivi", filled: false) { go("unfollow") } } else { pill("Suivre", filled: true) { go("follow") } }
            }
            switch r {
            case "friend":
                if (p.acts ?? []).contains(where: { $0.exos?.first?.i != nil }) { NavigationLink(value: V3Route.versus(p.u, "")) { pillLabel("Se comparer", filled: true) }.buttonStyle(.plain) }
                Menu { Button("Retirer de mes amis", role: .destructive) { go("remove") } } label: { pillLabel("Amis", filled: false) }
            case "out": pill("Demande envoyée", filled: false) { go("cancel") }
            case "in": pill("Accepter la demande", filled: true) { go("accept") }
            default: pill("Ajouter en ami", filled: p.vis != "public") { go("request") }
            }
        }
    }
    func pill(_ t: String, filled: Bool, _ a: @escaping () -> Void) -> some View { Button(action: a) { pillLabel(t, filled: filled) }.buttonStyle(.plain) }
    func pillLabel(_ t: String, filled: Bool) -> some View {
        Text(t).font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 46)
            .foregroundStyle(filled ? .white : V3C.ink)
            .background(filled ? AnyShapeStyle(V3C.accent) : AnyShapeStyle(V3C.fill), in: Capsule())
    }
    func go(_ a: String) { Task { _ = await Social.shared.act(a, u); if a == "block" || a == "unblock" { await Social.shared.refresh() }; await load() } }
}

// MARK: - Signaler, bloquer, modérer

struct SReportTarget: Identifiable {
    let u: String, name: String, type: String, owner: String, id: String, cid: String
}

struct SReportSheet: View {
    let t: SReportTarget
    @Environment(\.dismiss) private var dismiss
    @State private var busy = ""
    @State private var done = false
    @State private var err = ""
    private let reasons = ["Insultes ou harcèlement", "Propos haineux ou discriminatoires", "Contenu sexuel ou choquant", "Encourage un comportement dangereux", "Faux profil ou usurpation", "Spam ou publicité", "Photo ou contenu copié sans autorisation", "Autre"]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if done {
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 44)).foregroundStyle(V3C.green)
                            Text("Merci, c'est envoyé").font(.title3.weight(.bold))
                            Text("On regarde sous 24 heures. \(t.name) ne saura pas que tu as signalé.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                            Button("Bloquer aussi \(t.name)") { Task { _ = await Social.shared.act("block", t.u); await Social.shared.refresh(); dismiss() } }.buttonStyle(V3PrimaryStyle(height: 48))
                            Button("Terminé") { dismiss() }.foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity).padding(20).v3Card()
                    } else {
                        Text(t.type == "comment" ? "Pourquoi signales-tu ce commentaire ?" : t.type == "dish" ? "Pourquoi signales-tu ce plat ?" : t.type == "act" ? "Pourquoi signales-tu cette séance ?" : "Pourquoi signales-tu \(t.name) ?").foregroundStyle(.secondary)
                        V3Group {
                            ForEach(Array(reasons.enumerated()), id: \.offset) { i, r in
                                if i > 0 { V3Divider() }
                                Button { send(r) } label: {
                                    HStack { Text(r).foregroundStyle(V3C.ink); Spacer(); if busy == r { ProgressView() } else { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }
                                        .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                                }.buttonStyle(.plain).disabled(!busy.isEmpty)
                            }
                        }
                        if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red) }
                    }
                }.padding(16)
            }
            .background(V3Background())
            .navigationTitle("Signaler").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
        }.presentationDragIndicator(.visible)
    }
    func send(_ r: String) {
        busy = r; err = ""
        Task { @MainActor in
            do { _ = try await Social.shared.call("/social/report", "POST", ["u": t.u, "type": t.type, "owner": t.owner, "id": t.id, "cid": t.cid, "reason": r]); done = true }
            catch { err = error.localizedDescription }
            busy = ""
        }
    }
}

struct SBlockedPage: View {
    @ObservedObject private var s = Social.shared
    var body: some View {
        V3Page(title: "Personnes bloquées") {
            let list = s.me?.blocked ?? []
            if list.isEmpty { Text("Tu n'as bloqué personne.").foregroundStyle(.secondary) }
            else {
                V3Group {
                    ForEach(Array(list.enumerated()), id: \.element.u) { i, p in
                        if i > 0 { V3Divider() }
                        HStack {
                            VStack(alignment: .leading, spacing: 1) { Text(p.name).font(.callout.weight(.semibold)); Text("@\(p.u)").font(.footnote).foregroundStyle(.secondary) }
                            Spacer()
                            Button("Débloquer") { Task { _ = await s.act("unblock", p.u); await s.refresh() } }.foregroundStyle(V3C.accentSoft)
                        }.padding(.horizontal, 16).frame(minHeight: 58)
                    }
                }
            }
        }
    }
}

struct SReport: Decodable, Identifiable {
    var rid: String, by: String, byName: String, u: String, name: String, type: String, reason: String
    var txt: String?
    var t: Double
    var banned: Bool?
    var auto: Bool?
    var ph: [String]?
    var id: String { rid }
}

/// Modération : visible seulement pour l'administrateur (le serveur vérifie aussi).
struct SReportsPage: View {
    @State private var list: [SReport]?
    @State private var err = ""
    var body: some View {
        V3Page(title: "Signalements") {
            if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red) }
            if let list {
                if list.isEmpty { Text("Aucun signalement à traiter.").foregroundStyle(.secondary) }
                ForEach(list) { r in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(r.reason).font(.headline)
                        Text("\(["comment": "Commentaire", "act": "Séance", "dish": "Plat"][r.type] ?? "Profil") de \(r.name) (@\(r.u)) · signalé par @\(r.by) · \(SFmt.ago(r.t))").font(.footnote).foregroundStyle(.secondary)
                        if r.auto == true { Label("Déjà masqué : 3 personnes l'ont signalé", systemImage: "eye.slash.fill").font(.footnote.weight(.semibold)).foregroundStyle(NutC.mid) }
                        if let x = r.txt, !x.isEmpty { Text("« \(x) »").font(.subheadline) }
                        if let ph = r.ph, !ph.isEmpty { SPhotoStrip(u: r.u, ids: ph) }
                        HStack(spacing: 18) {
                            if r.type != "user" { Button(r.type == "act" ? "Retirer texte et photos" : "Supprimer") { run(r, "delete") }.foregroundStyle(.red) }
                            Button(r.banned == true ? "Réactiver" : "Suspendre", role: .destructive) { run(r, r.banned == true ? "unban" : "ban") }.foregroundStyle(.red)
                            Spacer()
                            Button("Ignorer") { run(r, "dismiss") }.foregroundStyle(.secondary)
                        }.font(.subheadline.weight(.semibold))
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                }
                Text("« Ignorer » remet le contenu en ligne s'il était masqué. Suspendre retire à la personne l'accès au social et la cache aux autres. Elle garde ses propres séances.").font(.footnote).foregroundStyle(.secondary)
            } else if err.isEmpty { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
        }.task { await load() }
    }
    func load() async { do { list = try await Social.shared.get([SReport].self, "/social/reports"); err = "" } catch { err = error.localizedDescription } }
    func run(_ r: SReport, _ a: String) {
        Task { @MainActor in
            do { _ = try await Social.shared.call("/social/moderate", "POST", ["rid": r.rid, "act": a]) } catch { err = error.localizedDescription }
            await load(); await Social.shared.reloadMe()
        }
    }
}

// MARK: - Confidentialité

struct SPrivacyPage: View {
    @ObservedObject private var s = Social.shared
    @State private var vis = "friends"
    @State private var sh: [String: Bool] = [:]
    @State private var pick = false
    @State private var ready = false
    let shares: [(String, String, String)] = [
        ("gym", "Séances de muscu", ""),
        ("loads", "Charges et répétitions", "Sinon, seulement les exercices et le nombre de séries"),
        ("prs", "Records", "Mis en avant dans le fil de tes amis"),
        ("run", "Course", "Distance et temps, jamais la carte GPS"),
        ("bike", "Vélo", "Distance et temps, jamais la carte GPS"),
        ("rank", "Classement de ma salle", "Ton volume de la semaine, visible par les gens de ta salle"),
    ]
    var body: some View {
        V3Page(title: "Confidentialité") {
            V3Header("Qui voit mon profil et mes séances")
            V3Group {
                radio("public", "globe", .green, "Tout le monde", "On peut te suivre sans demande"); V3Divider(inset: 58)
                radio("friends", "person.2.fill", .blue, "Mes amis", "Les autres doivent t'envoyer une demande"); V3Divider(inset: 58)
                radio("private", "lock.fill", .gray, "Personne", "Tu restes invisible, même dans Ma salle")
            }
            V3Header("Ce que je partage")
            V3Group {
                ForEach(Array(shares.enumerated()), id: \.offset) { i, x in
                    if i > 0 { V3Divider() }
                    Toggle(isOn: Binding(get: { sh[x.0] ?? true }, set: { sh[x.0] = $0; save() })) {
                        VStack(alignment: .leading, spacing: 2) { Text(x.1); if !x.2.isEmpty { Text(x.2).font(.footnote).foregroundStyle(.secondary) } }
                    }.tint(V3C.accent).padding(.horizontal, 16).padding(.vertical, 8)
                }
            }
            V3Header("Ma salle")
            V3Group {
                Button { pick = true } label: { V3Row(leading: Image(systemName: "mappin.circle.fill").font(.system(size: 26)).foregroundStyle(V3C.accent), title: s.me?.privacy.gym.map { SFmt.gym($0) } ?? "Choisir ma salle") }.buttonStyle(V3PressStyle())
            }
            Text("Ce que tu partages n'est visible que par les personnes autorisées ci-dessus. Tes mesures, tes photos de progrès et ta carte GPS restent toujours privées. Ta photo de profil est visible par les membres de l'app.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
            V3Group {
                NavigationLink(value: V3Route.socBlocked) { V3Row(leading: Image(systemName: "hand.raised.fill").foregroundStyle(.secondary).frame(width: 26), title: "Personnes bloquées", trailing: "\(s.me?.blocked.count ?? 0)") }.buttonStyle(V3PressStyle())
                if V3Store.shared.data?.user.admin == true {
                    V3Divider()
                    NavigationLink(value: V3Route.socReports) { V3Row(leading: Image(systemName: "flag.fill").foregroundStyle(.red).frame(width: 26), title: "Signalements", trailing: "\(s.me?.reports ?? 0)") }.buttonStyle(V3PressStyle())
                }
            }
            NavigationLink(value: V3Route.legal) { Text("Lire la politique de confidentialité et les conditions").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft) }.padding(.horizontal, 16)
        }
        .onAppear(perform: fill)
        .onChange(of: s.me?.privacy.vis) { _, _ in fill() }
        .sheet(isPresented: $pick) {
            SGymPicker(current: s.me?.privacy.gym, onboarding: false) { g in if let g { Task { await s.savePrivacy(["gym": ["chain": g.chain, "club": g.club]]); await s.refresh() } } }
        }
    }
    func fill() {
        guard let p = s.me?.privacy else { return }
        vis = p.vis ?? "friends"
        let x = p.share
        sh = ["gym": x?.gym ?? true, "loads": x?.loads ?? true, "prs": x?.prs ?? true, "run": x?.run ?? true, "bike": x?.bike ?? true, "rank": x?.rank ?? true]
        ready = true
    }
    func radio(_ v: String, _ icon: String, _ c: Color, _ t: String, _ sub: String) -> some View {
        Button { vis = v; Haptic.select(); save() } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 30, height: 30).background(c, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) { Text(t).foregroundStyle(V3C.ink); Text(sub).font(.footnote).foregroundStyle(.secondary) }
                Spacer()
                if vis == v { Image(systemName: "checkmark").font(.body.weight(.bold)).foregroundStyle(V3C.accent) }
            }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    func save() { guard ready else { return }; Task { await s.savePrivacy(["vis": vis, "share": sh]) } }
}

// MARK: - Notifications et classement de la salle

struct SNotifsPage: View {
    @ObservedObject private var s = Social.shared
    @State private var tab = 0
    @State private var rank: SRank?
    var body: some View {
        V3Page(title: "Activité") {
            V3Segment(options: ["Notifications", "Classement"], selected: $tab)
            if tab == 0 {
                if let inc = s.me?.incoming, !inc.isEmpty {
                    V3Header("Demandes · \(inc.count)")
                    V3Group { ForEach(Array(inc.enumerated()), id: \.element.u) { i, p in if i > 0 { V3Divider(inset: 66) }; SRequestRow(p: p) } }
                }
                if s.notifs.isEmpty { Text("Rien de nouveau pour l'instant.").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 30) }
                else {
                    V3Group {
                        ForEach(Array(s.notifs.enumerated()), id: \.offset) { i, n in
                            if i > 0 { V3Divider(inset: 64) }
                            NavigationLink(value: n.act != nil && (n.type == "like" || n.type == "comment" || n.type == "reply") ? V3Route.socAct(n.own ?? V3Store.shared.data?.user.handle ?? "", n.act!) : n.type == "dish" ? V3Route.recipes : n.type == "removed" ? V3Route.legal : n.type == "feedback" ? V3Route.feedbacks : V3Route.person(n.from ?? "")) {
                                HStack(alignment: .top, spacing: 12) {
                                    SAvatar(name: n.fromName ?? n.from ?? "?", size: 36, u: n.from)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(text(n)).font(.subheadline).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                                        Text(SFmt.ago(n.t)).font(.caption).foregroundStyle(.tertiary)
                                    }
                                    Spacer(minLength: 0)
                                    if n.fresh == true { Circle().fill(V3C.accent).frame(width: 8, height: 8).padding(.top, 6) }
                                }.padding(.horizontal, 16).padding(.vertical, 10).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            } else {
                if let r = rank {
                    if r.gym == nil {
                        NavigationLink(value: V3Route.socPrivacy) { V3Row(leading: Image(systemName: "mappin.circle.fill").font(.system(size: 26)).foregroundStyle(V3C.accent), title: "Indique ta salle", subtitle: "Pour voir le classement de ton club") }.buttonStyle(V3PressStyle()).v3Card()
                    } else {
                        V3Header("\(SFmt.gym(r.gym)) · cette semaine")
                        V3Group {
                            ForEach(Array(r.rows.enumerated()), id: \.element.u) { i, row in
                                if i > 0 { V3Divider(inset: 96) }
                                NavigationLink(value: V3Route.person(row.u)) {
                                    HStack(spacing: 12) {
                                        Text("\(i + 1)").v3Rounded(17, .bold).foregroundStyle(i < 3 ? V3C.accentSoft : .secondary).frame(width: 24)
                                        if row.me { V3Avatar(name: row.name, size: 34) } else { SAvatar(name: row.name, size: 34, u: row.u) }
                                        VStack(alignment: .leading, spacing: 1) { Text(row.me ? "Toi" : row.name).font(.callout.weight(.semibold)); Text("\(row.n) séance\(row.n > 1 ? "s" : "")").font(.caption).foregroundStyle(.secondary) }
                                        Spacer()
                                        Text(Fmt.tons(Int(row.vol))).v3Rounded(16, .semibold)
                                    }.padding(.horizontal, 16).frame(minHeight: 54).foregroundStyle(V3C.ink)
                                    .background(row.me ? V3C.accent.opacity(0.14) : .clear)
                                }.buttonStyle(.plain)
                            }
                        }
                        Text("Volume soulevé depuis lundi. Seuls tes amis et les profils publics de ta salle y figurent ; chacun peut s'en retirer dans Confidentialité.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
                    }
                } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
            }
        }
        .task { await s.refresh(); _ = try? await s.call("/notifs/seen", "POST"); rank = try? await s.get(SRank.self, "/social/gym/rank") }
        .onDisappear { for i in s.notifs.indices { s.notifs[i].fresh = false } }
    }
    func text(_ n: SNotif) -> AttributedString {
        let who = n.fromName ?? n.from ?? "Quelqu'un"
        var s: String
        switch n.type {
        case "req": s = "**\(who)** veut être ton ami"
        case "accept": s = "**\(who)** a accepté ta demande d'ami"
        case "like": s = "**\(who)** a réagi à ta séance \(n.actName ?? "")"
        case "comment": s = "**\(who)** a commenté \(n.actName ?? "ta séance") : « \(n.txt ?? "") »"
        case "reply": s = "**\(who)** a répondu à ton commentaire : « \(n.txt ?? "") »"
        case "follow": s = "**\(who)** s'est abonné à toi"
        case "dish": s = "**\(who)** aime ton plat \(n.actName ?? "")"
        case "removed": s = "Une publication a été retirée (\(n.actName ?? "")). Motif : \(n.txt ?? ""). Tu peux contester : voir les conditions."
        case "feedback": s = "**\(who)** signale un problème : \(n.txt ?? "")"
        case "report": s = "**\(who)** a envoyé un signalement : \(n.txt ?? "")"
        default: s = "**\(who)**"
        }
        return (try? AttributedString(markdown: s)) ?? AttributedString(s)
    }
}

// MARK: - Scanner le QR code d'un ami

struct SScanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var found: String?
    var body: some View {
        NavigationStack {
            Group {
                if let u = found {
                    SPersonPage(u: u)
                } else if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                    SScanner { text in if let h = Social.handle(from: text) { Haptic.note(.success); found = h } }
                        .ignoresSafeArea()
                        .overlay(alignment: .bottom) {
                            Text("Vise le QR code au dos de la carte d'un ami").font(.subheadline.weight(.semibold)).padding(.horizontal, 16).padding(.vertical, 10)
                                .v3Glass(Capsule(), interactive: false).padding(.bottom, 40)
                        }
                } else {
                    Text("Le scanner n'est pas disponible sur cet appareil. Autorise l'appareil photo dans les Réglages de l'iPhone.").multilineTextAlignment(.center).foregroundStyle(.secondary).padding(30)
                }
            }
            .navigationTitle(found == nil ? "Scanner" : "").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
            .navigationDestination(for: V3Route.self) { V3RouteView(route: $0, open: { _ in }) }
        }
    }
}

struct SScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced, isHighlightingEnabled: true)
        v.delegate = context.coordinator
        try? v.startScanning()
        return v
    }
    func updateUIViewController(_ v: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> C { C(onCode: onCode) }
    final class C: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ s: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for i in items { if case .barcode(let b) = i, let t = b.payloadStringValue { onCode(t); s.stopScanning(); return } }
        }
    }
}
