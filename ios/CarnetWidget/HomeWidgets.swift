import SwiftUI
import WidgetKit

// Widgets de l'iPhone en style V3 : fond sombre avec la lueur de ta couleur, gros chiffres, icônes d'Apple.

enum WColor {
    static func accent(_ k: String?) -> Color {
        switch k {
        case "rouge": return Color(red: 0.84, green: 0.07, blue: 0.1)
        case "bleu": return Color(red: 0.08, green: 0.58, blue: 0.55)
        case "rose": return Color(red: 0.84, green: 0.28, blue: 0.7)
        case "or": return Color(red: 0.76, green: 0.53, blue: 0.14)
        case "carbone": return Color(red: 0.42, green: 0.48, blue: 0.56)
        default: return Color(red: 0.94, green: 0.29, blue: 0.07)
        }
    }
    static func gradient(_ k: String?) -> [Color] {
        switch k {
        case "rouge": return [Color(red: 0.95, green: 0.25, blue: 0.22), Color(red: 0.78, green: 0.05, blue: 0.08)]
        case "bleu": return [Color(red: 0.3, green: 0.88, blue: 0.72), Color(red: 0.2, green: 0.5, blue: 0.9)]
        case "rose": return [Color(red: 1, green: 0.52, blue: 0.74), Color(red: 0.68, green: 0.27, blue: 0.88)]
        case "or": return [Color(red: 1, green: 0.87, blue: 0.55), Color(red: 0.85, green: 0.62, blue: 0.2)]
        case "carbone": return [Color(red: 0.93, green: 0.95, blue: 0.98), Color(red: 0.5, green: 0.55, blue: 0.62)]
        default: return [Color(red: 1, green: 0.7, blue: 0.24), Color(red: 0.94, green: 0.27, blue: 0.07)]
        }
    }
    /// Deuxième couleur du fond, en bas.
    static func low(_ k: String?) -> Color {
        switch k {
        case "rouge": return Color(red: 0.26, green: 0.01, blue: 0.03)
        case "bleu": return Color(red: 0.2, green: 0.07, blue: 0.3)
        case "rose": return Color(red: 0.08, green: 0.1, blue: 0.4)
        case "or": return Color(red: 0.3, green: 0.18, blue: 0.03)
        case "carbone": return Color(red: 0.09, green: 0.1, blue: 0.125)
        default: return Color(red: 0.45, green: 0.08, blue: 0.02)
        }
    }
    static func glow(_ k: String?) -> Color {
        switch k {
        case "rouge": return Color(red: 0.34, green: 0.025, blue: 0.04)
        case "bleu": return Color(red: 0.04, green: 0.28, blue: 0.27)
        case "rose": return Color(red: 0.36, green: 0.07, blue: 0.3)
        case "or": return Color(red: 0.38, green: 0.26, blue: 0.06)
        case "carbone": return Color(red: 0.17, green: 0.19, blue: 0.225)
        default: return Color(red: 0.4, green: 0.09, blue: 0.03)
        }
    }
}

private struct BG: View {
    let palette: String?
    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.045, blue: 0.06)
            LinearGradient(colors: [.clear, WColor.low(palette).opacity(0.7)], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [WColor.glow(palette), .clear], center: .topTrailing, startRadius: 0, endRadius: 220)
        }
    }
}

struct BriefEntry: TimelineEntry {
    let date: Date
    let brief: Brief?
}

struct BriefProvider: TimelineProvider {
    static let sample = Brief(next: "Pecs A", at: nil, flame: 4, volume: 12400, kind: "gym", today: "Pecs A", sub: "8 exercices · 55 min", state: "todo", week: [1, 0, 1, 2, 0, 0, 0], sessions: 2, goal: 4, sid: "", palette: "orange")
    func placeholder(in context: Context) -> BriefEntry { BriefEntry(date: .now, brief: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (BriefEntry) -> Void) { completion(BriefEntry(date: .now, brief: context.isPreview ? Self.sample : (Brief.read() ?? Self.sample))) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<BriefEntry>) -> Void) {
        // nouveau jour à minuit : « aujourd'hui » change
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        completion(Timeline(entries: [BriefEntry(date: .now, brief: Brief.read())], policy: .after(min(midnight, Date().addingTimeInterval(3600)))))
    }
}

private func symbol(_ k: String?) -> String { k == "run" ? "figure.run" : k == "bike" ? "figure.outdoor.cycle" : k == "gym" ? "dumbbell.fill" : "moon.zzz.fill" }
/// La flamme, aux couleurs du thème.
private struct Flame: View {
    let palette: String?
    var size: CGFloat = 30
    var body: some View {
        Image(systemName: "flame.fill").font(.system(size: size, weight: .bold)).foregroundStyle(LinearGradient(colors: WColor.gradient(palette), startPoint: .top, endPoint: .bottom)).widgetAccentable().accessibilityHidden(true)
    }
}
private let letters = ["L", "M", "M", "J", "V", "S", "D"]

/// Les 7 jours de la semaine en pastilles : fait (couleur), aujourd'hui (entouré), à venir (gris).
private struct WeekDots: View {
    let week: [Int]
    let palette: String?
    var size: CGFloat = 20
    var labels = true
    var body: some View {
        HStack(spacing: size * 0.3) {
            ForEach(0..<7, id: \.self) { i in
                let v = i < week.count ? week[i] : 0
                VStack(spacing: 3) {
                    ZStack {
                        Circle().fill(v == 1 ? AnyShapeStyle(LinearGradient(colors: WColor.gradient(palette), startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white.opacity(0.12)))
                        if v == 2 { Circle().stroke(WColor.accent(palette), lineWidth: 2) }
                        if v == 1 { Image(systemName: "checkmark").font(.system(size: size * 0.45, weight: .heavy)).foregroundStyle(.white) }
                    }.frame(width: size, height: size)
                    if labels { Text(letters[i]).font(.system(size: 11, weight: .semibold)).foregroundStyle(v == 2 ? WColor.accent(palette) : .secondary) }
                }
            }
        }
    }
}

// MARK: - Séance du jour

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AntaresToday", provider: BriefProvider()) { e in TodayView(entry: e) }
            .configurationDisplayName("Séance du jour")
            .description("Ce qui est prévu aujourd'hui, et un toucher pour commencer.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

private struct TodayView: View {
    @Environment(\.widgetFamily) var family
    let entry: BriefEntry
    var b: Brief? { entry.brief }
    var title: String { b?.state == "done" ? "Fait aujourd'hui" : b?.state == "todo" ? "Aujourd'hui" : "Aujourd'hui" }
    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                ZStack { AccessoryWidgetBackground(); VStack(spacing: 0) { Image(systemName: b?.state == "done" ? "checkmark" : symbol(b?.kind)).font(.system(size: 18, weight: .bold)).widgetAccentable(); Text(b?.state == "done" ? "Fait" : b?.state == "todo" ? "Go" : "Repos").font(.system(size: 11, weight: .bold)) } }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Label(title, systemImage: symbol(b?.kind)).font(.caption2.weight(.bold)).widgetAccentable()
                    Text(b?.today.flatMap { $0.isEmpty ? nil : $0 } ?? "Jour de repos").font(.headline).lineLimit(1)
                    Text(b?.sub ?? "").font(.caption2).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading)
            case .systemMedium:
                HStack(spacing: 14) {
                    main
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 10) {
                        HStack(spacing: 4) { Flame(palette: b?.palette, size: 16); Text("\(b?.flame ?? 0)").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white) }
                        WeekDots(week: b?.week ?? [], palette: b?.palette, size: 15, labels: true)
                        if b?.state == "todo" && b?.kind == "gym" {
                            Text("Commencer").font(.caption.weight(.bold)).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 28)
                                .background(LinearGradient(colors: WColor.gradient(b?.palette), startPoint: .leading, endPoint: .trailing), in: Capsule())
                        }
                    }
                }
            default:
                main
            }
        }
        .widgetURL(URL(string: b?.state == "todo" && b?.kind == "gym" ? "antares://start" : "antares://home"))
        .containerBackground(for: .widget) { BG(palette: b?.palette) }
    }
    var main: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(WColor.gradient(b?.palette)[0])
            Image(systemName: symbol(b?.kind)).font(.system(size: 26, weight: .semibold)).foregroundStyle(LinearGradient(colors: WColor.gradient(b?.palette), startPoint: .top, endPoint: .bottom)).widgetAccentable().padding(.vertical, 4).accessibilityHidden(true)
            Text(b?.today.flatMap { $0.isEmpty ? nil : $0 } ?? "Jour de repos").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.7)
            Text(b?.sub ?? "Ouvre l'app une fois pour remplir le widget").font(.caption2).foregroundStyle(.white.opacity(0.65)).lineLimit(2)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Ma semaine et la flamme

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AntaresWeek", provider: BriefProvider()) { e in WeekView(entry: e) }
            .configurationDisplayName("Ma semaine")
            .description("Ta flamme et tes séances de la semaine.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct WeekView: View {
    @Environment(\.widgetFamily) var family
    let entry: BriefEntry
    var b: Brief? { entry.brief }
    var done: Int { b?.sessions ?? 0 }
    var goal: Int { max(1, b?.goal ?? 3) }
    var left: String { done >= goal ? "Semaine validée" : "Encore \(goal - done) séance\(goal - done > 1 ? "s" : "")" }
    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                Gauge(value: Double(min(done, goal)), in: 0...Double(goal)) { Image(systemName: "flame.fill") } currentValueLabel: { Text("\(b?.flame ?? 0)").font(.system(size: 16, weight: .bold)) }
                    .gaugeStyle(.accessoryCircular).widgetAccentable()
            case .accessoryInline:
                Label("\(b?.flame ?? 0) sem., \(done)/\(goal) séances", systemImage: "flame.fill")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(Image(systemName: "flame.fill")) \(b?.flame ?? 0) sem. · \(done)/\(goal)").font(.caption.weight(.bold)).widgetAccentable()
                    WeekDots(week: b?.week ?? [], palette: b?.palette, size: 12, labels: false)
                    Text(left).font(.caption2).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading)
            case .systemMedium:
                HStack(spacing: 16) {
                    flame
                    VStack(alignment: .leading, spacing: 10) {
                        WeekDots(week: b?.week ?? [], palette: b?.palette, size: 22)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(done)/\(goal)").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                            Text("séances").font(.caption).foregroundStyle(.white.opacity(0.65))
                            Spacer()
                            if let v = b?.volume, v > 0 { Text("\(Double(v) / 1000, specifier: "%.1f") t").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(WColor.accent(b?.palette)) }
                        }
                        Text(left).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.75))
                    }
                }
            default:
                VStack(alignment: .leading, spacing: 8) {
                    flame
                    WeekDots(week: b?.week ?? [], palette: b?.palette, size: 13, labels: false)
                    Text(left).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.8)
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .widgetURL(URL(string: "antares://week"))
        .containerBackground(for: .widget) { BG(palette: b?.palette) }
    }
    var flame: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Flame(palette: b?.palette)
            Text("\(b?.flame ?? 0)").font(.system(size: 40, weight: .heavy, design: .rounded)).contentTransition(.numericText()).foregroundStyle(.white)
            Text("sem.").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
        }
    }
}
