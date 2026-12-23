import SwiftUI

// MARK: - Couleurs et fond

/// Les thèmes au choix (Réglages › Apparence). Les clés (orange, rouge…) ne changent pas :
/// le choix enregistré, les widgets et la montre continuent de fonctionner.
enum V3Palette: String, CaseIterable, Identifiable {
    case orange, rouge, bleu, rose
    case or, carbone   // avec Premium
    var premium: Bool { self == .or || self == .carbone }
    var id: String { rawValue }
    var name: String {
        switch self {
        case .orange: return "Magma"
        case .rouge: return "Rubis"
        case .bleu: return "Aurore"
        case .rose: return "Nébuleuse"
        case .or: return "Or"
        case .carbone: return "Carbone"
        }
    }
    var accent: Color {
        switch self {
        case .orange: return Color(red: 0.94, green: 0.29, blue: 0.07)
        case .rouge: return Color(red: 0.84, green: 0.07, blue: 0.1)
        case .bleu: return Color(red: 0.08, green: 0.58, blue: 0.55)
        case .rose: return Color(red: 0.84, green: 0.28, blue: 0.7)
        case .or: return Color(red: 0.76, green: 0.53, blue: 0.14)
        case .carbone: return Color(red: 0.42, green: 0.48, blue: 0.56)
        }
    }
    var soft: Color {
        switch self {
        case .orange: return Color(red: 1, green: 0.58, blue: 0.3)
        case .rouge: return Color(red: 1, green: 0.42, blue: 0.4)
        case .bleu: return Color(red: 0.38, green: 0.9, blue: 0.76)
        case .rose: return Color(red: 0.98, green: 0.6, blue: 0.86)
        case .or: return Color(red: 0.95, green: 0.76, blue: 0.38)
        case .carbone: return Color(red: 0.84, green: 0.88, blue: 0.94)
        }
    }
    /// Dégradé des grandes surfaces (écran d'ouverture, lancement de séance, carte athlète).
    var gradient: [Color] {
        switch self {
        case .orange: return [Color(red: 1, green: 0.7, blue: 0.24), Color(red: 0.94, green: 0.27, blue: 0.07), Color(red: 0.5, green: 0.04, blue: 0.03)]
        case .rouge: return [Color(red: 0.95, green: 0.25, blue: 0.22), Color(red: 0.78, green: 0.05, blue: 0.08), Color(red: 0.27, green: 0.01, blue: 0.03)]
        case .bleu: return [Color(red: 0.3, green: 0.88, blue: 0.72), Color(red: 0.2, green: 0.5, blue: 0.9), Color(red: 0.36, green: 0.2, blue: 0.72)]
        case .rose: return [Color(red: 1, green: 0.52, blue: 0.74), Color(red: 0.68, green: 0.27, blue: 0.88), Color(red: 0.22, green: 0.2, blue: 0.72)]
        case .or: return [Color(red: 1, green: 0.87, blue: 0.55), Color(red: 0.85, green: 0.62, blue: 0.2), Color(red: 0.55, green: 0.34, blue: 0.07)]
        case .carbone: return [Color(red: 0.93, green: 0.95, blue: 0.98), Color(red: 0.5, green: 0.55, blue: 0.62), Color(red: 0.12, green: 0.13, blue: 0.16)]
        }
    }
    /// Dégradé des boutons, plus foncé pour que le texte blanc reste lisible.
    var button: [Color] {
        switch self {
        case .orange: return [Color(red: 0.95, green: 0.36, blue: 0.06), Color(red: 0.78, green: 0.12, blue: 0.05)]
        case .rouge: return [Color(red: 0.86, green: 0.1, blue: 0.11), Color(red: 0.56, green: 0.02, blue: 0.05)]
        case .bleu: return [Color(red: 0.05, green: 0.54, blue: 0.51), Color(red: 0.2, green: 0.36, blue: 0.85)]
        case .rose: return [Color(red: 0.86, green: 0.26, blue: 0.6), Color(red: 0.42, green: 0.26, blue: 0.86)]
        case .or: return [Color(red: 0.78, green: 0.55, blue: 0.15), Color(red: 0.5, green: 0.31, blue: 0.06)]
        case .carbone: return [Color(red: 0.38, green: 0.42, blue: 0.48), Color(red: 0.13, green: 0.14, blue: 0.17)]
        }
    }
    /// Lueur du haut du fond.
    var glow: Color {
        switch self {
        case .orange: return Color(red: 0.4, green: 0.09, blue: 0.03)
        case .rouge: return Color(red: 0.34, green: 0.025, blue: 0.04)
        case .bleu: return Color(red: 0.04, green: 0.28, blue: 0.27)
        case .rose: return Color(red: 0.36, green: 0.07, blue: 0.3)
        case .or: return Color(red: 0.38, green: 0.26, blue: 0.06)
        case .carbone: return Color(red: 0.17, green: 0.19, blue: 0.225)
        }
    }
    /// Couleur du bas du fond.
    var glow2: Color {
        switch self {
        case .orange: return Color(red: 0.45, green: 0.08, blue: 0.02)
        case .rouge: return Color(red: 0.26, green: 0.01, blue: 0.03)
        case .bleu: return Color(red: 0.2, green: 0.07, blue: 0.3)
        case .rose: return Color(red: 0.08, green: 0.1, blue: 0.4)
        case .or: return Color(red: 0.3, green: 0.18, blue: 0.03)
        case .carbone: return Color(red: 0.09, green: 0.1, blue: 0.125)
        }
    }
}

/// Le décor du thème : braises qui montent du bas (Magma, Rubis, Or), voile de plusieurs couleurs (Aurore, Nébuleuse) ou fibre tressée (Carbone).
struct V3ThemeTexture: View {
    let p: V3Palette
    var body: some View {
        switch p {
        case .orange, .rouge, .or:
            LinearGradient(colors: [.clear, .clear, p.glow2.opacity(0.75)], startPoint: .top, endPoint: .bottom)
        case .bleu:
            LinearGradient(colors: [Color(red: 0.03, green: 0.25, blue: 0.24), Color(red: 0.06, green: 0.12, blue: 0.32), p.glow2], startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.75)
        case .rose:
            LinearGradient(colors: [Color(red: 0.32, green: 0.05, blue: 0.24), Color(red: 0.18, green: 0.07, blue: 0.36), p.glow2], startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.75)
        case .carbone:
            // La fibre brille en haut et s'efface vers le bas, pour laisser lire les listes.
            Image(uiImage: V3Carbon.tile).resizable(resizingMode: .tile)
                .overlay(LinearGradient(stops: [.init(color: .white.opacity(0.1), location: 0), .init(color: .clear, location: 0.3), .init(color: .white.opacity(0.05), location: 0.55), .init(color: .clear, location: 0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.75), location: 0.35), .init(color: .black.opacity(0.35), location: 1)], startPoint: .top, endPoint: .bottom))
        }
    }
}

/// Motif de la fibre de carbone (sergé 2/2), dessiné une seule fois puis répété : aucun coût au défilement.
enum V3Carbon {
    static let tile: UIImage = {
        let cell: CGFloat = 4, n = 4, side = cell * CGFloat(n)
        let f = UIGraphicsImageRendererFormat(); f.scale = 3; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { r in
            let c = r.cgContext, space = CGColorSpaceCreateDeviceRGB()
            func grey(_ w: CGFloat) -> CGColor { UIColor(red: w * 0.95, green: w * 0.98, blue: w * 1.06, alpha: 1).cgColor }
            for y in 0..<n { for x in 0..<n {
                let box = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)
                let across = (x + y) % 4 < 2   // fil horizontal ou vertical : chacun attrape la lumière dans son sens
                let shades = across ? [grey(0.15), grey(0.215), grey(0.12)] : [grey(0.05), grey(0.095), grey(0.04)]
                c.saveGState(); c.clip(to: box)
                if let g = CGGradient(colorsSpace: space, colors: shades as CFArray, locations: [0, 0.45, 1]) {
                    c.drawLinearGradient(g, start: box.origin, end: across ? CGPoint(x: box.minX, y: box.maxY) : CGPoint(x: box.maxX, y: box.minY), options: [])
                }
                c.restoreGState()
            } }
        }
    }()
}

enum V3C {
    static var palette: V3Palette { V3Palette(rawValue: UserDefaults.standard.string(forKey: "v3Accent") ?? "") ?? .orange }
    static var light: Bool { UserDefaults.standard.bool(forKey: "v3Light") }
    static var scheme: ColorScheme { light ? .light : .dark }
    static var accent: Color { palette.accent }
    static var accentSoft: Color { light ? palette.accent : palette.soft }
    static var gradient: [Color] { palette.gradient }
    static var accentGradient: LinearGradient { LinearGradient(colors: palette.button, startPoint: .topLeading, endPoint: .bottomTrailing) }
    /// Couleur du texte et des traits (blanc en sombre, presque noir en clair).
    static var ink: Color { light ? Color(red: 0.1, green: 0.09, blue: 0.12) : .white }
    static var fill: Color { light ? Color.black.opacity(0.07) : Color(white: 0.18) }
    static var track: Color { light ? Color.black.opacity(0.08) : Color(white: 0.17) }
    static var card: Color { light ? .white.opacity(0.92) : Color(red: 0.125, green: 0.118, blue: 0.141).opacity(0.72) }
    static var line: Color { light ? Color.black.opacity(0.1) : Color(red: 0.33, green: 0.33, blue: 0.35).opacity(0.65) }
    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let muscle = Color(white: 0.23)
    static let muscleLine = Color(white: 0.05)
    static let bodyBase = Color(white: 0.085)
    static var mediaBG: [Color] { light ? [Color(white: 0.93), Color(white: 0.86)] : [Color(white: 0.16), Color(white: 0.09)] }
}

/// Fond avec la lueur de la couleur choisie en haut (comme la version web).
struct V3Background: View {
    var body: some View {
        let p = V3C.palette
        ZStack {
            if V3C.light {
                Color(red: 0.965, green: 0.957, blue: 0.95)
                RadialGradient(colors: [p.accent.opacity(0.22), p.accent.opacity(0.08), .clear], center: UnitPoint(x: 0.5, y: -0.06), startRadius: 0, endRadius: 520)
                RadialGradient(colors: [p.gradient[2].opacity(0.12), .clear], center: UnitPoint(x: 0, y: 1), startRadius: 0, endRadius: 380)
            } else {
                Color(red: 0.024, green: 0.02, blue: 0.027)
                V3ThemeTexture(p: p)
                RadialGradient(colors: [p.glow, p.glow.opacity(0.45), .clear], center: UnitPoint(x: 0.5, y: -0.06), startRadius: 0, endRadius: 520)
            }
        }.ignoresSafeArea()
    }
}

// MARK: - Verre (Liquid Glass sur iOS 26, matière floutée avant)

extension View {
    @ViewBuilder func v3Glass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(interactive ? Glass.regular.tint(tint).interactive() : Glass.regular.tint(tint), in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
                .background((tint ?? .clear).opacity(0.35), in: shape)
                .overlay(shape.stroke(.white.opacity(0.2), lineWidth: 0.5))
        }
    }
    func v3Card(_ radius: CGFloat = 26) -> some View {
        self.background(V3C.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(V3C.ink.opacity(V3C.light ? 0.06 : 0.08), lineWidth: 0.5))
    }
    func v3Rounded(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> some View {
        modifier(V3RoundedFont(size: size, weight: weight))
    }
}

/// Les chiffres arrondis de l'app. Ils suivent la taille de texte choisie dans les Réglages de l'iPhone.
struct V3RoundedFont: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    func body(content: Content) -> some View { content.font(.system(size: size * unit, weight: weight, design: .rounded)).monospacedDigit() }
}

/// Bouton rond en verre (chevron, infos…).
struct V3RoundButton: View {
    let symbol: String
    var size: CGFloat = 44
    var tint: Color? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.4, weight: .semibold))
                .frame(width: size, height: size).contentShape(Circle())
        }.buttonStyle(.plain).foregroundStyle(tint ?? .white).v3Glass(Circle(), interactive: true)
    }
}

/// Bouton principal orange (Commencer, Valider…), avec un petit ressort à l'appui.
struct V3PrimaryStyle: ButtonStyle {
    var height: CGFloat = 56
    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label.font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: height).contentShape(Capsule())
        // Magma et Rubis : verre teinté. Les autres ont deux couleurs : leur dégradé passe sous le verre.
        let plain = V3C.palette == .orange || V3C.palette == .rouge
        let edge = Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(V3C.palette == .carbone ? 0.55 : 0), .white.opacity(V3C.palette == .carbone ? 0.08 : 0)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
        if #available(iOS 26.0, *) {
            if plain { label.glassEffect(Glass.regular.tint(V3C.accent).interactive(), in: Capsule()) }
            else { label.background(V3C.accentGradient, in: Capsule()).overlay(edge).glassEffect(Glass.regular.interactive(), in: Capsule()) }
        } else {
            label.background(V3C.accentGradient, in: Capsule()).overlay(edge)
                .shadow(color: V3C.accent.opacity(0.35), radius: 16, y: 8)
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .animation(V3Motion.touch, value: configuration.isPressed)
        }
    }
}
struct V3PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(V3Motion.touch, value: configuration.isPressed)
    }
}

// MARK: - En-têtes de section, lignes

struct V3Header: View {
    let text: String
    let pro: Bool
    init(_ t: String, pro: Bool = false) { text = t; self.pro = pro }
    var body: some View {
        HStack(spacing: 6) { Text(text.prefix(1).uppercased() + text.dropFirst()).font(.headline).foregroundStyle(V3C.ink.opacity(0.72)).accessibilityAddTraits(.isHeader); if pro { V3ProStar(size: 13) } }.padding(.horizontal, 4).padding(.top, 6).padding(.bottom, -4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct V3Tile: View {
    let emoji: String
    let value: String
    var unit: String = ""
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            V3Glyph(emoji).frame(minHeight: 26, alignment: .leading)
            (Text(value).font(.system(.title2, design: .rounded, weight: .bold))
             + Text(unit).font(.system(.subheadline, design: .rounded, weight: .medium)).foregroundColor(.secondary))
                .monospacedDigit().contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(22).accessibilityElement(children: .combine)
    }
}

// MARK: - La flamme (taille selon les semaines de suite, vacille doucement)

struct V3Flame: View {
    let weeks: Int
    var base: CGFloat = 50
    @State private var flicker = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var size: CGFloat { weeks >= 6 ? base * 1.25 : weeks >= 3 ? base : base * 0.66 }
    private var blue: Bool { weeks >= 12 }
    var body: some View {
        ZStack {
            if weeks >= 3 {
                Circle().fill(RadialGradient(colors: [(blue ? Color.cyan : Color.orange).opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: size * 0.75))
                    .frame(width: size * 1.5, height: size * 1.5)
                    .scaleEffect(flicker ? 1.12 : 1).opacity(flicker ? 0.9 : 0.55)
            }
            Text("🔥").font(.system(size: size))
                .hueRotation(.degrees(blue ? 185 : 0)).saturation(blue ? 1.4 : 1)
                .scaleEffect(x: flicker ? 1.05 : 0.98, y: flicker ? 1.09 : 1, anchor: .bottom)
                .rotationEffect(.degrees(flicker ? 2 : -2), anchor: .bottom)
        }
        .frame(width: size * 1.3, height: size * 1.3)
        .onAppear { if !reduce { withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { flicker = true } } }
        .accessibilityLabel("\(weeks) semaines de suite")
    }
}

// MARK: - Mannequin (style A : anatomique, noir et gris, muscles travaillés en orange)

/// Lecture des chemins SVG utilisés pour le mannequin (commandes M L C H V Z, h v relatives).
struct SVGPath: Shape {
    let d: String
    var mirrored = false
    static let box = CGSize(width: 100, height: 210)

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let sx = rect.width / Self.box.width, sy = rect.height / Self.box.height
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + (mirrored ? Self.box.width - x : x) * sx, y: rect.minY + y * sy)
        }
        var tokens: [String] = []
        var cur = ""
        for ch in d {
            if ch.isLetter { if !cur.isEmpty { tokens.append(cur); cur = "" }; tokens.append(String(ch)) }
            else if ch == " " || ch == "," { if !cur.isEmpty { tokens.append(cur); cur = "" } }
            else if ch == "-" && !cur.isEmpty && !cur.hasSuffix("e") { tokens.append(cur); cur = "-" }
            else { cur.append(ch) }
        }
        if !cur.isEmpty { tokens.append(cur) }
        var i = 0, cmd = "M"
        var x: CGFloat = 0, y: CGFloat = 0
        func n() -> CGFloat { defer { i += 1 }; return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0 }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { cmd = String(c); i += 1; if cmd == "Z" || cmd == "z" { p.closeSubpath(); continue } }
            switch cmd {
            case "M": x = n(); y = n(); p.move(to: pt(x, y)); cmd = "L"
            case "L": x = n(); y = n(); p.addLine(to: pt(x, y))
            case "H": x = n(); p.addLine(to: pt(x, y))
            case "V": y = n(); p.addLine(to: pt(x, y))
            case "h": x += n(); p.addLine(to: pt(x, y))
            case "v": y += n(); p.addLine(to: pt(x, y))
            case "l": x += n(); y += n(); p.addLine(to: pt(x, y))
            case "C":
                let x1 = n(), y1 = n(), x2 = n(), y2 = n(); x = n(); y = n()
                p.addCurve(to: pt(x, y), control1: pt(x1, y1), control2: pt(x2, y2))
            default: i += 1
            }
        }
        return p
    }
}

enum BodyMap {
    static let silhouette = "M50 3 C43.5 3 40.5 8.5 41 15.5 C41.4 21 43.2 25 45 28.5 C41 31.5 36 34 31 35.5 C24.5 37.5 21.5 43 21.5 52 C20 62 19.5 72 21 80 C17.5 91 16.5 102 17.5 112 C16 116 16.5 121 20 122.5 C23.5 123 26 119 26.5 114 C28 102 31 90 32 80 C33 70 34 62 35.5 58 C35 72 35.5 84 36.5 94 C33 108 32 128 35 150 C33 166 34 182 37 197 C36 201 38 204 42 204 C46 204 47 200 46.5 196 C48 182 48.8 166 48 152 L49.5 112 L50.5 112 L52 152 C51.2 166 52 182 53.5 196 C53 200 54 204 58 204 C62 204 64 201 63 197 C66 182 67 166 65 150 C68 128 67 108 63.5 94 C64.5 84 65 72 64.5 58 C66 62 67 70 68 80 C69 90 72 102 73.5 114 C74 119 76.5 123 80 122.5 C83.5 121 84 116 82.5 112 C83.5 102 82.5 91 79 80 C80.5 72 80 62 78.5 52 C78.5 43 75.5 37.5 69 35.5 C64 34 59 31.5 55 28.5 C56.8 25 58.6 21 59 15.5 C59.5 8.5 56.5 3 50 3 Z"
    static let front: [(String, String)] = [
        ("trapezes", "M45 29 C42 32 38 34 35 36 L44 37 Z"),
        ("epaules", "M35 36 C28 36 23.5 42 24 52 C27 51 30 49.5 32 47 C33 42 35 39.5 39 38 Z"),
        ("pecs", "M49.5 38.5 L39.5 38.5 C34 41 32.5 48 33.5 54.5 C38 58.5 45 58.5 49.5 55.5 Z"),
        ("biceps", "M24 53.5 C21.5 60 21.5 69 23.5 77.5 L29.5 76.5 C31 69 31.5 60 31.5 49.5 C29 51.5 26.5 52.8 24 53.5 Z"),
        ("avantbras", "M23.5 79.5 C20 89 18.5 100 19.5 111 L24.5 111.5 C26.5 101 28.5 90 29.5 78.5 Z"),
        ("abdos", "M43.5 60 h5.6 v8.8 h-5.6 Z M43.5 70.6 h5.6 v8.8 h-5.6 Z M43.8 81.2 h5.3 v10 h-5.3 Z"),
        ("obliques", "M42 59.5 C37.5 63 36 75 37.5 92 L42.5 92 Z"),
        ("quadris", "M38 99 C33.5 112 33.5 130 36.5 147.5 L47 147.5 C48.5 132 48 114 46.5 103 Z"),
        ("adducteurs", "M47.2 103.5 C49.2 112 49.6 124 48.6 136 L49.6 136 L49.6 104.5 Z"),
        ("mollets", "M37 152.5 C34.6 165 35.5 180 38 195 L44.6 195 C46 180 47 165 46.6 152.5 Z"),
    ]
    static let back: [(String, String)] = [
        ("trapezes", "M50 28 L44 30.5 L36 36 L42 40 L46 50 L50 61 Z"),
        ("epaules", "M35 36 C28 36 23.5 42 24 52 C27 51 30 49.5 32 47 C33 42 35.5 39.5 41 39.5 Z"),
        ("dos", "M45.5 51 C39 52 35.5 60 37.5 79 L48.6 85 L49.6 63 Z"),
        ("lombaires", "M44 84 L49.6 87 L49.6 96 L42.5 96 Z"),
        ("triceps", "M24 53.5 C21.5 60 21.5 69 23.5 77.5 L29.5 76.5 C31 69 31.5 60 31.5 49.5 C29 51.5 26.5 52.8 24 53.5 Z"),
        ("avantbras", "M23.5 79.5 C20 89 18.5 100 19.5 111 L24.5 111.5 C26.5 101 28.5 90 29.5 78.5 Z"),
        ("fessiers", "M38.5 97 C35.5 104 37 113 48.6 114 L49.6 97.5 Z"),
        ("ischios", "M37 116 C34.5 129 35.5 141 37.8 150 L47.8 150 C49 138 49.2 126 48.8 116 Z"),
        ("mollets", "M36.6 153.5 C32.5 163 34 177 38.6 193 L45.6 193 C47.2 177 48.2 164 46.8 153.5 Z"),
    ]
    /// Noms de l'app (« Pecs », « Dos »…) vers les zones du dessin.
    static func zones(_ muscles: [String]) -> (front: Set<String>, back: Set<String>) {
        var f = Set<String>(), b = Set<String>()
        for m in muscles {
            switch m {
            case "Pecs": f.insert("pecs")
            case "Épaules": f.insert("epaules"); b.insert("epaules")
            case "Biceps": f.insert("biceps")
            case "Triceps": b.insert("triceps")
            case "Avant-bras": f.insert("avantbras"); b.insert("avantbras")
            case "Abdos": f.formUnion(["abdos", "obliques"])
            case "Dos": b.formUnion(["dos", "trapezes", "lombaires"])
            case "Quadriceps": f.formUnion(["quadris", "adducteurs"])
            case "Fessiers": b.insert("fessiers")
            case "Ischios": b.insert("ischios")
            case "Mollets": f.insert("mollets"); b.insert("mollets")
            default: break
            }
        }
        return (f, b)
    }
}

struct BodyFigure: View {
    let parts: [(String, String)]
    let on: Set<String>
    var body: some View {
        ZStack {
            SVGPath(d: BodyMap.silhouette).fill(V3C.bodyBase)
            ForEach([false, true], id: \.self) { m in
                ForEach(parts, id: \.0) { part in
                    let hot = on.contains(part.0)
                    SVGPath(d: part.1, mirrored: m)
                        .fill(hot ? AnyShapeStyle(LinearGradient(colors: [V3C.palette.soft, V3C.palette.accent], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(V3C.muscle))
                    SVGPath(d: part.1, mirrored: m).stroke(hot ? V3C.palette.glow : V3C.muscleLine, lineWidth: 0.6)
                }
            }
        }.aspectRatio(100.0 / 210.0, contentMode: .fit)
    }
}

/// Face et dos côte à côte.
struct BodyPair: View {
    let muscles: [String]
    var height: CGFloat = 44
    var body: some View {
        let z = BodyMap.zones(muscles)
        HStack(spacing: height * 0.08) {
            BodyFigure(parts: BodyMap.front, on: z.front)
            BodyFigure(parts: BodyMap.back, on: z.back)
        }.frame(height: height)
        .accessibilityLabel(muscles.isEmpty ? "Corps entier" : muscles.joined(separator: ", "))
    }
}
