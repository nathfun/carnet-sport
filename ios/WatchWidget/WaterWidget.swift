import SwiftUI
import WidgetKit

// L'eau et la prochaine collation sur le cadran. Un cadran ne s'anime pas : le niveau change à chaque verre noté.

private struct WaterEntry: TimelineEntry {
    let date: Date
    let fuel: WristFuel?
}

private struct WaterProvider: TimelineProvider {
    private static var sample: WristFuel {
        WristFuel(day: WristFuel.key(.now), n: 5, goal: 10, base: 8, done: false, takes: [])
    }
    func placeholder(in context: Context) -> WaterEntry { WaterEntry(date: .now, fuel: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (WaterEntry) -> Void) {
        completion(WaterEntry(date: .now, fuel: WristFuel.read() ?? (context.isPreview ? Self.sample : nil)))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaterEntry>) -> Void) {
        let now = Date(), fuel = WristFuel.read()
        let today = Calendar.current.startOfDay(for: now)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(86400)
        // L'affichage change à l'heure d'une prise, quand elle est passée, et à minuit.
        var dates: [Date] = [now, tomorrow]
        for t in fuel?.takes ?? [] {
            dates.append(t.due)
            dates.append(Date(timeIntervalSince1970: t.at / 1000 + 3 * 3600 + 1))
        }
        let entries = dates.filter { $0 >= now }.sorted().map { WaterEntry(date: $0, fuel: fuel) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private struct WaterFace: View {
    @Environment(\.widgetFamily) private var family
    let entry: WaterEntry
    private static let blue = Color(red: 0.42, green: 0.84, blue: 1)

    var body: some View {
        let f = entry.fuel?.on(entry.date), take = f?.next(entry.date)
        content(f, take)
            .widgetURL(URL(string: family == .accessoryRectangular && take != nil ? "carnet://\(take?.k ?? "eau")" : "carnet://eau"))
            .containerBackground(for: .widget) { Color.clear }
    }

    @ViewBuilder private func content(_ f: WristFuel?, _ take: WristTake?) -> some View {
        let part = f?.part ?? 0, n = WristFuel.liters(f?.n ?? 0), goal = WristFuel.liters(f?.goal ?? 0)
        switch family {
        case .accessoryCircular:
            Gauge(value: part) { Image(systemName: "drop.fill") } currentValueLabel: {
                VStack(spacing: -1) {
                    Image(systemName: part >= 1 ? "checkmark" : "waterbottle.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(Self.blue).widgetAccentable()
                    Text(f == nil ? "Eau" : n).font(.system(size: 12, weight: .bold, design: .rounded))
                }
            }
            .gaugeStyle(.accessoryCircularCapacity).tint(Self.blue)
            .accessibilityLabel(f == nil ? "Eau" : "Eau, \(n) litres sur \(goal)")
        case .accessoryCorner:
            Image(systemName: "waterbottle.fill").font(.title3).foregroundStyle(Self.blue).widgetAccentable()
                .widgetLabel { Gauge(value: part) { Text("Eau") } currentValueLabel: { Text(n) }.tint(Self.blue) }
        case .accessoryInline:
            if let take { Label("\(take.title) à \(take.hour)", systemImage: "fork.knife") }
            else { Label(f == nil ? "Eau" : "\(n) L sur \(goal)", systemImage: "drop.fill") }
        default:
            VStack(alignment: .leading, spacing: 2) {
                if let take {
                    Label(take.due <= entry.date ? "\(take.title) à prendre" : "\(take.title) à \(take.hour)", systemImage: "fork.knife")
                        .font(.headline).foregroundStyle(.orange).widgetAccentable().lineLimit(1).minimumScaleFactor(0.7)
                    Text(take.n).font(.caption).lineLimit(1)
                } else {
                    Label("Eau", systemImage: "waterbottle.fill").font(.headline).foregroundStyle(Self.blue).widgetAccentable()
                    if f == nil { Text("Ouvre l'app sur l'iPhone").font(.caption).lineLimit(1) }
                }
                if f != nil {
                    Gauge(value: part) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity).tint(Self.blue)
                    Text("\(n) L sur \(goal)").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WristFuel.kind, provider: WaterProvider()) { WaterFace(entry: $0) }
            .configurationDisplayName("Eau et collations")
            .description("Ton eau du jour et ta prochaine collation.")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryCorner, .accessoryInline])
    }
}
