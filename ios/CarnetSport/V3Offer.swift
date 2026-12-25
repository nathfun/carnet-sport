import SwiftUI

// MARK: - Fin de séance sans Premium : 3 analyses offertes, puis une proposition au bon moment
// Le moteur décide (coach.js) : jamais d'offre tant qu'il reste une analyse, et une par semaine au plus.

struct CoachFree: Decodable { let left: Int; let used: Bool }
struct CoachSamples: Decodable { let last, rec: String }

/// Les trois barres : pleines tant que l'analyse est à prendre.
struct V3Pips: View {
    let left: Int
    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<3, id: \.self) { i in
                Capsule().fill(V3C.ink.opacity(0.15)).frame(width: 26, height: 8)
                    .overlay { Capsule().fill(V3C.accentSoft).scaleEffect(x: i < 3 - left ? 0 : 1, anchor: .leading).opacity(i < 3 - left ? 0 : 1) }
            }
            Text(left == 3 ? "3 analyses offertes" : left > 0 ? "Il t'en reste \(left)" : "C'était la dernière analyse offerte").font(.subheadline.weight(.semibold)).contentTransition(.opacity).padding(.leading, 5)
        }.animation(V3Motion.pass, value: left).accessibilityElement(children: .combine)
    }
}

/// « Analyser ma séance ». Pendant la lecture, la carte garde sa taille : rien ne saute.
struct V3FreeCard: View {
    let left, sets: Int
    let reading: Bool
    let go: () -> Void
    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) { Text("L'analyse de Braizy").font(.title3.weight(.bold)); Text("Ce qui a progressé, et quoi faire la prochaine fois.").foregroundStyle(.secondary) }.fixedSize(horizontal: false, vertical: true)
                V3Pips(left: left)
                Button("Analyser ma séance", action: go).buttonStyle(V3PrimaryStyle(height: 54)).disabled(reading)
            }.opacity(reading ? 0 : 1).accessibilityHidden(reading)
            VStack(spacing: 6) { Text("Braizy relit ta séance").font(.title3.weight(.bold)); Text("\(sets) série\(sets > 1 ? "s" : ""), comparée\(sets > 1 ? "s" : "") aux dernières fois").font(.subheadline).foregroundStyle(.secondary) }
                .multilineTextAlignment(.center).opacity(reading ? 1 : 0).offset(y: reading ? 0 : 10).accessibilityHidden(!reading)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card().animation(V3Motion.pass, value: reading)
    }
}

/// La proposition : une carte dorée, et « Plus tard » suffit pour la fermer.
struct V3OfferCard: View {
    let title, text, button: String
    let buy, later: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.title3.weight(.bold)).foregroundStyle(V3Gold.light)
            Text(text).font(.callout).foregroundStyle(Color(red: 0.92, green: 0.85, blue: 0.7)).padding(.top, 5).padding(.bottom, 16)
            Button(button, action: buy).buttonStyle(V3GoldStyle())
            Button(action: later) { Text("Plus tard").font(.body.weight(.semibold)).foregroundStyle(Color(red: 0.92, green: 0.85, blue: 0.7)).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle()) }.buttonStyle(.plain)
        }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 6)
            .background(LinearGradient(colors: [Color(red: 0.36, green: 0.24, blue: 0.05), Color(red: 0.17, green: 0.11, blue: 0.03)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Un record : la barre se lève et le poids passe de l'ancien au nouveau.
struct V3RecordHero: View {
    let rec: CoachEnd.Rec
    let plates: Int
    @State private var up = false
    var body: some View {
        VStack(spacing: 2) {
            ZStack { V3Mascot(mood: up ? .fiere : .present, height: 148, arms: true, plates: plates, rod: V3Gold.mid); if up { V3Sparks() } }.padding(.bottom, 10)
            Text("Nouveau record").font(.body.weight(.bold)).foregroundStyle(V3Gold.text)
            Text("\(Fmt.num(up || rec.old == 0 ? rec.kg : rec.old)) kg × \(rec.r)").font(.system(size: 54, weight: .heavy, design: .rounded)).monospacedDigit().tracking(-1.5).contentTransition(.numericText(value: up ? rec.kg : rec.old)).lineLimit(1).minimumScaleFactor(0.5)
            Text("\(rec.n)." + (rec.oe > 0 ? " Ta force estimée passe de \(rec.oe) à \(rec.e) kg." : "")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity).padding(.top, 14).padding(.bottom, 4)
        .background { RadialGradient(colors: [V3Gold.mid.opacity(V3C.light ? 0.3 : 0.34), .clear], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 210).padding(-40).opacity(up ? 1 : 0).allowsHitTesting(false) }
        .accessibilityElement(children: .combine)
        .task { try? await Task.sleep(nanoseconds: 450_000_000); guard !Task.isCancelled else { return }; Haptic.hit(.heavy); withAnimation(V3Motion.calm ? V3Motion.pass : .smooth(duration: 0.9)) { up = true } }
    }
}
