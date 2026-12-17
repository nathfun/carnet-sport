import SwiftUI
import WidgetKit

private struct NextEntry:TimelineEntry {
    let date:Date
    let brief:Brief?
}
private struct NextProvider:TimelineProvider {
    func placeholder(in context:Context)->NextEntry { NextEntry(date:.now,brief:Brief(next:"Ma séance",at:nil,flame:2,volume:1200)) }
    func getSnapshot(in context:Context,completion:@escaping(NextEntry)->Void) {completion(context.isPreview ? placeholder(in:context) : NextEntry(date:.now,brief:Brief.read()))}
    func getTimeline(in context:Context,completion:@escaping(Timeline<NextEntry>)->Void) {
        completion(Timeline(entries:[NextEntry(date:.now,brief:Brief.read())],policy:.after(.now.addingTimeInterval(3600))))
    }
}
private struct NextView:View {
    @Environment(\.widgetFamily) var family
    let entry:NextEntry
    var body:some View {
        VStack(alignment:.leading,spacing:4) {
            Label(entry.brief.map{"\($0.flame) sem."} ?? "Carnet",systemImage:"flame.fill")
                .font(.caption.bold()).foregroundStyle(.orange).widgetAccentable()
            Text(entry.brief?.next ?? "Mes séances").font(.headline).lineLimit(2).minimumScaleFactor(0.7)
            if let b=entry.brief {
                if let t=b.at {Text(Date(timeIntervalSince1970:t/1000),style:.date).font(.caption2)}
                #if os(iOS)
                if family == .systemSmall { Label("\(b.volume) kg",systemImage:"dumbbell").font(.caption.bold()) }
                #endif
            }
        }.frame(maxWidth:.infinity,alignment:.leading).privacySensitive()
        .containerBackground(for:.widget) { Color(red:0.14,green:0.08,blue:0.05) }
    }
}
struct NextWidget:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"CarnetNext",provider:NextProvider()) { entry in NextView(entry:entry) }
            .configurationDisplayName("Carnet")
            .description("Accéder aux séances.")
            #if os(iOS)
            .supportedFamilies([.systemSmall,.accessoryRectangular])
            #else
            .supportedFamilies([.accessoryRectangular])
            #endif
    }
}
