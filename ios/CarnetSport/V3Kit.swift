import SwiftUI
import Charts

// MARK: - Les icônes : une seule famille, des couleurs qui veulent dire quelque chose

/// Le moteur de l'app envoie des émojis. Ici, chacun devient une icône d'Apple et une couleur, la même partout.
enum V3Sym {
    static func of(_ emoji: String) -> (name: String, color: Color)? {
        let key = String(String.UnicodeScalarView(emoji.unicodeScalars.filter { $0.value != 0xFE0F }))
        guard let (name, color) = table(key), UIImage(systemName: name) != nil else { return nil }
        return (name, color)
    }
    /// « 💪 Prendre du muscle » : l'icône d'un côté, le texte de l'autre.
    static func split(_ text: String) -> (symbol: String?, text: String) {
        guard let first = text.first, first.unicodeScalars.first.map({ $0.value > 0x2000 }) == true, let s = of(String(first)) else { return (nil, text) }
        return (s.name, text.dropFirst().trimmingCharacters(in: .whitespaces))
    }
    private static func table(_ e: String) -> (String, Color)? {
        switch e {
        case "🏋": return ("dumbbell.fill", V3C.accentSoft)
        case "💪", "🦍": return ("figure.strengthtraining.traditional", V3C.accentSoft)
        case "🏃": return ("figure.run", .blue)
        case "🚴": return ("figure.outdoor.cycle", V3C.green)
        case "🦵": return ("figure.walk", .blue)
        case "🦶": return ("shoeprints.fill", .teal)
        case "🔥": return ("flame.fill", .orange)
        case "🏆": return ("trophy.fill", .yellow)
        case "🏅": return ("medal.fill", .yellow)
        case "🎯": return ("target", .red)
        case "🎉": return ("party.popper.fill", .pink)
        case "🎁": return ("gift.fill", .pink)
        case "⏱": return ("stopwatch.fill", .cyan)
        case "⏰": return ("clock.fill", .cyan)
        case "📅", "📆": return ("calendar", .red)
        case "⚡": return ("bolt.fill", .yellow)
        case "🚀": return ("gauge.with.dots.needle.67percent", .purple)
        case "⚙": return ("gearshape.fill", .gray)
        case "🧰": return ("wrench.and.screwdriver.fill", .gray)
        case "⛰": return ("mountain.2.fill", .brown)
        case "🛣": return ("road.lanes", .gray)
        case "❤", "🫀": return ("heart.fill", .red)
        case "🫁": return ("lungs.fill", .pink)
        case "📏", "〰": return ("ruler.fill", .teal)
        case "🏁": return ("flag.checkered", V3C.accentSoft)
        case "⚖": return ("scalemass.fill", .indigo)
        case "📈": return ("chart.line.uptrend.xyaxis", V3C.green)
        case "🌱": return ("leaf.fill", V3C.green)
        case "🔁": return ("repeat", V3C.accentSoft)
        case "💡": return ("lightbulb.fill", .yellow)
        case "📋": return ("list.clipboard.fill", V3C.accentSoft)
        case "✍": return ("square.and.pencil", V3C.accentSoft)
        case "💧": return ("drop.fill", .cyan)
        case "🍽", "🍎", "🍱": return ("fork.knife", V3C.green)
        case "🍳": return ("frying.pan.fill", .orange)
        case "📷": return ("barcode.viewfinder", .purple)
        case "💬": return ("bubble.left.and.text.bubble.right.fill", V3C.accentSoft)
        case "🌍": return ("globe.europe.africa.fill", .blue)
        case "👥": return ("person.2.fill", .blue)
        case "🔒": return ("lock.fill", .gray)
        case "🏟": return ("building.2.fill", V3C.accentSoft)
        case "📍": return ("mappin.and.ellipse", .red)
        case "😴", "😌": return ("moon.zzz.fill", .indigo)
        default: return nil
        }
    }
}

/// Une icône en couleur. Un émoji sans équivalent (un aliment, par exemple) s'affiche tel quel.
struct V3Glyph: View {
    let emoji: String
    var size: CGFloat = 20
    /// Largeur réservée, pour aligner les textes d'une liste.
    var width: CGFloat? = nil
    var tint: Color? = nil
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    init(_ emoji: String, size: CGFloat = 20, width: CGFloat? = nil, tint: Color? = nil) {
        self.emoji = emoji; self.size = size; self.width = width; self.tint = tint
    }
    var body: some View {
        Group {
            if let s = V3Sym.of(emoji) {
                Image(systemName: s.name).font(.system(size: size * unit, weight: .semibold)).symbolRenderingMode(.hierarchical).foregroundStyle(tint ?? s.color)
            } else { Text(emoji).font(.system(size: size * unit * 1.1)) }
        }.frame(width: width).accessibilityHidden(true)
    }
}

/// L'icône d'une ligne de liste, dans son carré arrondi, comme dans les Réglages de l'iPhone.
struct V3Badge: View {
    let emoji: String
    var size: CGFloat = 34
    init(_ emoji: String, size: CGFloat = 34) { self.emoji = emoji; self.size = size }
    var body: some View {
        let c = V3Sym.of(emoji)?.color ?? V3C.accentSoft
        V3Glyph(emoji, size: size * 0.5).frame(width: size, height: size)
            .background(c.opacity(V3C.light ? 0.16 : 0.2), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

extension Text {
    /// Un texte précédé d'une icône, qui grandit avec lui.
    init(symbol: String, _ text: String) { self.init("\(Image(systemName: symbol)) \(text)") }
    /// Pareil, quand l'icône est encore un émoji au début du texte.
    init(glyph text: String) {
        let s = V3Sym.split(text)
        if let n = s.symbol { if s.text.isEmpty { self.init("\(Image(systemName: n))") } else { self.init(symbol: n, s.text) } } else { self.init(verbatim: text) }
    }
}

// MARK: - La page à scène : l'essentiel en grand, le détail dans un panneau qui monte par-dessus

/// Le panneau de l'accueil, partagé par les grandes pages.
struct V3Panel: ViewModifier {
    @Binding var covered: Bool
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 140)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                // Descend plus bas que le contenu, pour que la scène ne réapparaisse pas en fin de page.
                UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous).fill(V3C.sheet)
                    .overlay(alignment: .top) {
                        UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
                            .stroke(V3C.ink.opacity(0.16), lineWidth: 0.5).frame(height: 80).mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center))
                    }
                    .padding(.bottom, -900)
            }
            .background(GeometryReader { g in
                let up = g.frame(in: .scrollView).minY < 190
                Color.clear.onChange(of: up, initial: true) { _, v in withAnimation(V3Motion.pass) { covered = v } }
            })
    }
}

/// La petite poignée en haut du panneau.
struct V3Grip: View {
    var body: some View { Capsule().fill(V3C.ink.opacity(0.25)).frame(width: 36, height: 5).frame(maxWidth: .infinity).accessibilityHidden(true) }
}

struct V3StagePage<Hero: View, Panel: View, Trailing: View>: View {
    let title: String
    @ViewBuilder let hero: Hero
    @ViewBuilder let panel: Panel
    @ViewBuilder let trailing: Trailing
    @State private var covered = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(title).font(.largeTitle.weight(.bold)).accessibilityAddTraits(.isHeader)
                        Spacer()
                        trailing
                    }.padding(.horizontal, 20).frame(minHeight: 48)
                    hero
                }
                .foregroundStyle(V3C.ink).padding(.top, 4).padding(.bottom, 50).frame(maxWidth: .infinity, alignment: .leading)
                .v3Lag()
                VStack(alignment: .leading, spacing: 22) { V3Grip(); panel }.modifier(V3Panel(covered: $covered)).zIndex(1)
            }
        }
        .scrollIndicators(.hidden)
        .background(V3Scene())
        .overlay(alignment: .top) {
            // Le grand titre se réduit quand le panneau le recouvre, comme dans les apps d'Apple.
            Text(title).font(.headline).foregroundStyle(V3C.ink).frame(maxWidth: .infinity).frame(height: 40)
                .background { LinearGradient(stops: [.init(color: V3C.sheet, location: 0.7), .init(color: V3C.sheet.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: .top) }
                .opacity(covered ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// La même mise en page pour une page ouverte depuis une autre : la flèche de retour reste, le titre arrive quand le panneau recouvre la scène.
struct V3DetailStage<Hero: View, Panel: View>: View {
    let title: String
    @ViewBuilder let hero: Hero
    @ViewBuilder let panel: Panel
    @State private var covered = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) { hero }
                    .foregroundStyle(V3C.ink).padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 36).frame(maxWidth: .infinity, alignment: .leading)
                    .v3Lag()
                VStack(alignment: .leading, spacing: 22) { V3Grip(); panel }.modifier(V3Panel(covered: $covered)).zIndex(1)
            }
        }
        .scrollIndicators(.hidden)
        .background(V3Scene())
        .overlay(alignment: .top) {
            LinearGradient(colors: [V3C.sheet, V3C.sheet.opacity(0)], startPoint: .center, endPoint: .bottom)
                .ignoresSafeArea(edges: .top).frame(height: 24).opacity(covered ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
        }
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { Text(title).font(.headline).foregroundStyle(V3C.ink).lineLimit(1).opacity(covered ? 1 : 0) } }
    }
}

/// Les chiffres d'une scène : le premier en très grand, les autres à côté.
struct V3Figures: View {
    typealias Item = (value: String, label: String)
    let main: Item
    var others: [Item] = []
    var size: CGFloat = 44
    @ScaledMetric(relativeTo: .largeTitle) private var unit: CGFloat = 1
    init(main: Item, others: [Item] = [], size: CGFloat = 44) { self.main = main; self.others = others; self.size = size }
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 22) {
            item(main.value, main.label, .system(size: size * unit, weight: .heavy)).layoutPriority(1)
            ForEach(Array(others.enumerated()), id: \.offset) { _, o in item(o.value, o.label, .title3.weight(.bold)) }
            Spacer(minLength: 0)
        }.foregroundStyle(V3C.ink)
    }
    private func item(_ v: String, _ l: String, _ f: Font) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(f).monospacedDigit().tracking(-0.5).contentTransition(.numericText())
            Text(l).font(.footnote).foregroundStyle(V3C.ink.opacity(0.7))
        }.lineLimit(1).minimumScaleFactor(0.6).accessibilityElement(children: .combine)
    }
}

/// Titre d'une partie de page.
struct V3Section: View {
    let text: String
    var more: String = ""
    var action: (() -> Void)? = nil
    init(_ text: String, more: String = "", action: (() -> Void)? = nil) { self.text = text; self.more = more; self.action = action }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(text).font(.title2.weight(.bold)).foregroundStyle(V3C.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button { Haptic.select(); action() } label: {
                    HStack(spacing: 4) { Text(more); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minHeight: 32).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
            }
        }.padding(.bottom, -10)
    }
}

// MARK: - Le graphique à parcourir au doigt

enum V3Unit {
    /// La même écriture partout pour une valeur de graphique.
    static func text(_ v: Double, _ f: String) -> String {
        switch f {
        case "pace": return v > 0 ? "\(Int(v) / 60):\(String(format: "%02d", Int(v) % 60)) /km" : "0"
        case "km1": return Fmt.num(v, v < 10 ? 1 : 0) + " km"
        case "km0": return Fmt.num(v, 0) + " km"
        case "kmh": return Fmt.num(v, 1) + " km/h"
        case "t": return v >= 1000 ? Fmt.num(v / 1000) + " t" : Fmt.num(v, 0) + " kg"
        default: return Fmt.num(v, 0)
        }
    }
}

/// Choisir une barre d'un graphique sans axes : un simple toucher suffit, et le doigt peut aussi glisser d'une barre à l'autre.
/// La barre choisie reste affichée ; toucher la dernière ramène à la période en cours.
private struct V3PickBar: ViewModifier {
    let count: Int
    @Binding var pick: Int?
    @State private var hold: String?
    @State private var width: CGFloat = 0

    private func choose(_ i: Int) {
        let i = min(max(i, 0), count - 1), new: Int? = i == count - 1 ? nil : i
        guard new != pick else { return }
        pick = new
        Haptic.select()
    }
    func body(content: Content) -> some View {
        content
            .chartXSelection(value: $hold)
            .onChange(of: hold) { _, v in if let v, let i = Int(v) { choose(i) } }
            .background(GeometryReader { g in
                Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { _, w in width = w }
            })
            .contentShape(Rectangle())
            .simultaneousGesture(SpatialTapGesture().onEnded { t in
                guard count > 0, width > 0 else { return }
                choose(Int(t.location.x / width * CGFloat(count)))
            })
    }
}
extension View {
    /// Les barres doivent porter leur rang en abscisse (« 0 », « 1 »…).
    func v3PickBar(count: Int, _ pick: Binding<Int?>) -> some View { modifier(V3PickBar(count: count, pick: pick)) }
}

/// Un graphique des performances : le chiffre de la dernière période en grand, le doigt donne les autres.
struct V3PerfChart: View {
    let c: V3.PVChart
    let color: Color
    /// En grand sur la scène, sans carte ni titre.
    var big = false
    @State private var sel: Int?

    private var last: Int { max(c.v.count - 1, 0) }
    private var at: Int { sel.map { min(max($0, 0), last) } ?? last }
    private var label: String { c.x.indices.contains(at) ? c.x[at] : "" }
    private var mean: Double {
        let past = c.v.dropLast().drop(while: { $0 <= 0 }).filter { c.inv != true || $0 > 0 }
        return past.isEmpty ? 0 : past.reduce(0, +) / Double(past.count)
    }
    /// Une allure se lit à l'envers : plus la barre est haute, plus on court vite.
    private func height(_ v: Double) -> Double {
        guard c.inv == true else { return v }
        let some = c.v.filter { $0 > 0 }
        guard v > 0, let top = some.max(), let low = some.min() else { return 0 }
        return (top - v) + (top - low) * 0.35 + 1
    }
    private var caption: String {
        if sel != nil { return at == last ? "en ce moment" : label.first?.isNumber == true ? "semaine du \(label)" : label }
        if let g = c.goal, g > 0 { return "en cours, objectif \(V3Unit.text(g, c.f))" }
        return mean > 0 ? "en cours, \(V3Unit.text(mean, c.f)) en moyenne" : c.n
    }

    var body: some View {
        if c.v.contains(where: { $0 > 0 }) {
            if big { content } else { content.padding(18).v3Card() }
        }
    }
    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                if !big { Text(c.t).font(.subheadline.weight(.semibold)).foregroundStyle(color) }
                Text(c.v.isEmpty ? "" : V3Unit.text(c.v[at], c.f)).font(big ? .system(.largeTitle, design: .default, weight: .heavy) : .title.weight(.bold))
                    .monospacedDigit().contentTransition(.numericText()).animation(V3Motion.touch, value: at)
                Text(caption).font(.subheadline).foregroundStyle(V3C.ink.opacity(big ? 0.78 : 0.62)).lineLimit(1).minimumScaleFactor(0.8)
            }
            bars
            HStack { Text(c.x.first ?? ""); Spacer(); Text("maintenant") }.font(.caption).foregroundStyle(V3C.ink.opacity(big ? 0.7 : 0.6)).accessibilityHidden(true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var bars: some View {
        Chart {
            ForEach(Array(c.v.enumerated()), id: \.offset) { i, v in
                BarMark(x: .value("Période", String(i)), y: .value("Valeur", height(v)), width: .ratio(0.72))
                    .foregroundStyle(i == at ? AnyShapeStyle(color.gradient) : AnyShapeStyle(V3C.ink.opacity(big ? 0.26 : 0.18))).cornerRadius(6)
                    .accessibilityLabel(c.x.indices.contains(i) ? c.x[i] : "Période \(i + 1)").accessibilityValue(V3Unit.text(v, c.f))
            }
            if let g = c.goal, g > 0 { rule(g, V3C.green, "Objectif") }
            else if c.inv != true, mean > 0 { rule(mean, V3C.ink.opacity(0.45), "Moyenne") }
        }
        .chartYAxis(.hidden).chartXAxis(.hidden)
        .frame(height: big ? 190 : 130)
        .v3PickBar(count: c.v.count, $sel)
        .animation(V3Motion.touch, value: at)
    }
    private func rule(_ v: Double, _ color: Color, _ name: String) -> some ChartContent {
        RuleMark(y: .value(name, v)).foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4])).accessibilityLabel(name)
    }
}

// MARK: - La page qui naît de sa carte

/// La transition « zoom » d'Apple (iOS 18) : la carte touchée grandit jusqu'à devenir la page, et on la referme en la tirant.
private struct V3ZoomKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }
extension EnvironmentValues {
    var v3Zoom: Namespace.ID? { get { self[V3ZoomKey.self] } set { self[V3ZoomKey.self] = newValue } }
}
extension V3Route {
    /// Seulement les pages qui s'ouvrent depuis une grande carte.
    var zooms: Bool {
        switch self {
        case .model, .chargeMax, .chronos, .pace, .nutrition, .scanner, .recipes, .nutGoal, .nutReview, .nutPrefs, .coach: return true
        default: return false
        }
    }
}
private struct V3ZoomFrom: ViewModifier {
    let route: V3Route
    @Environment(\.v3Zoom) private var ns
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *), let ns { content.matchedTransitionSource(id: route, in: ns) } else { content }
    }
}
extension View {
    /// La carte de départ.
    func v3ZoomFrom(_ route: V3Route) -> some View { modifier(V3ZoomFrom(route: route)) }
    /// La page d'arrivée. iOS 26.0 et 26.1 gèrent mal ce zoom : elles gardent le glissement habituel.
    @ViewBuilder func v3ZoomTo(_ route: V3Route, _ ns: Namespace.ID, on: Bool) -> some View {
        if !on || !route.zooms { self }
        else if #available(iOS 26.2, *) { navigationTransition(.zoom(sourceID: route, in: ns)) }
        else if #available(iOS 26.0, *) { self }
        else if #available(iOS 18.0, *) { navigationTransition(.zoom(sourceID: route, in: ns)) }
        else { self }
    }
    /// Une icône qui bondit une fois en arrivant : réservée aux réussites.
    func v3Cheer() -> some View { modifier(V3Cheer()) }
}
private struct V3Cheer: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content.symbolEffect(.bounce, options: .speed(0.8), value: on)
            .onAppear { guard !V3Motion.calm else { return }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { on = true } }
    }
}
