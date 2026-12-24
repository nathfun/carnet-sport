import SwiftUI

// MARK: - Le calendrier de la flamme

/// Ce qui nourrit la flamme, avec les mêmes règles que le moteur : la muscu compte, et toutes les activités pour qui n'en fait pas.
struct V3FlameWeeks {
    let d: V3
    static let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.firstWeekday = 2; c.locale = Locale(identifier: "fr_FR"); return c }()
    private static let keys: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f }()
    static func key(_ date: Date) -> String { keys.string(from: date) }

    var gymOnly: Bool { d.settings.sports.lowercased().contains("muscu") }
    var goal: Int { max(d.home.goal, 1) }
    func info(_ day: Date) -> V3.CalDay? { d.cal[Self.key(day)] }
    func count(_ day: Date) -> Int { (info(day)?.k ?? []).filter { !gymOnly || $0 == "gym" }.count }
    func total(_ week: [Date]) -> Int { week.reduce(0) { $0 + count($1) } }
    func valid(_ week: [Date]) -> Bool { total(week) >= goal }

    /// Les semaines entières du mois : une semaine à cheval sur deux mois reste lisible d'un coup d'œil.
    static func weeks(of month: Date) -> [[Date]] {
        guard let span = cal.dateInterval(of: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: span.start) + 5) % 7
        guard var monday = cal.date(byAdding: .day, value: -lead, to: span.start) else { return [] }
        var out: [[Date]] = []
        while monday < span.end {
            let first = monday
            out.append((0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: first) })
            guard let next = cal.date(byAdding: .day, value: 7, to: first) else { break }
            monday = next
        }
        return out
    }
}

struct V3FlamePage: View {
    let d: V3
    @State private var month = Date()
    @State private var selected = Date()
    @State private var detail: IDBox?
    private var cal: Calendar { V3FlameWeeks.cal }
    private var fw: V3FlameWeeks { V3FlameWeeks(d: d) }
    private static let fr = Locale(identifier: "fr_FR")

    var body: some View {
        V3DetailStage(title: "Ma flamme") { hero } panel: {
            if let r = d.home.flameBest, r.n > 0 { record(r) }
            calendar
            dayList
        }
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
    }

    // MARK: La scène

    private var hero: some View {
        let n = d.home.flame, left = fw.goal - d.home.sessions
        return HStack(spacing: 14) {
            V3Flame(weeks: max(n, 1), base: 72).saturation(n > 0 ? 1 : 0.2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                V3Figures(main: ("\(n)", n > 1 ? "semaines de suite" : "semaine de suite"), size: 56)
                Text(left <= 0 ? "Cette semaine est validée." : "Encore \(left) séance\(left > 1 ? "s" : "") pour valider cette semaine.")
                    .font(.subheadline.weight(.medium)).foregroundStyle(V3C.ink.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Le record

    /// Mon record : en cours, ou ce qu'il reste pour l'égaler. Un appui montre le mois où il s'est terminé.
    private func record(_ r: V3.FlameBest) -> some View {
        let n = d.home.flame, now = n >= r.n, left = r.n - n
        return Button {
            guard r.to > 0 else { return }
            Haptic.select()
            withAnimation(V3Motion.pass) { month = Date(timeIntervalSince1970: r.to / 1000) }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Image(systemName: "trophy.fill").font(.title3).foregroundStyle(.orange).frame(width: 44, height: 44)
                        .background(Color.orange.opacity(0.16), in: Circle()).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mon record").font(.subheadline).foregroundStyle(.secondary)
                        Text("\(r.n) semaine\(r.n > 1 ? "s" : "") de suite").font(.title3.weight(.bold)).monospacedDigit()
                        if r.from > 0 { Text(period(r, now: now)).font(.footnote).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 0)
                }
                if !now {
                    GeometryReader { g in
                        Capsule().fill(V3C.track)
                            .overlay(alignment: .leading) { Capsule().fill(Color.orange).frame(width: n > 0 ? max(8, g.size.width * CGFloat(n) / CGFloat(r.n)) : 0) }
                    }.frame(height: 8).accessibilityHidden(true)
                }
                Text(now ? "C'est ta série en cours : chaque semaine validée le repousse." : "Encore \(left) semaine\(left > 1 ? "s" : "") pour l'égaler.")
                    .font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(V3C.ink).frame(maxWidth: .infinity, alignment: .leading).padding(16).v3Card().contentShape(Rectangle())
        }.buttonStyle(V3PressStyle()).accessibilityElement(children: .combine)
    }
    private func period(_ r: V3.FlameBest, now: Bool) -> String {
        func text(_ date: Date) -> String { date.formatted(.dateTime.day().month(.abbreviated).year().locale(Self.fr)) }
        let from = Date(timeIntervalSince1970: r.from / 1000)
        if now { return "Depuis le \(text(from))" }
        let last = cal.date(byAdding: .day, value: 6, to: Date(timeIntervalSince1970: r.to / 1000)) ?? from
        return "Du \(text(from)) au \(text(last))"
    }

    // MARK: Le mois

    private var calendar: some View {
        let weeks = V3FlameWeeks.weeks(of: month)
        let done = weeks.joined().filter { cal.isDate($0, equalTo: month, toGranularity: .month) }.reduce(0) { $0 + fw.count($1) }
        let ok = weeks.filter { fw.valid($0) }.count
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(monthTitle).font(.title2.weight(.bold)).contentTransition(.numericText()).accessibilityAddTraits(.isHeader)
                    Text("\(done) séance\(done > 1 ? "s" : "") · \(ok) semaine\(ok > 1 ? "s" : "") validée\(ok > 1 ? "s" : "")")
                        .font(.subheadline).foregroundStyle(.secondary).monospacedDigit().contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                V3RoundButton(symbol: "chevron.left", tint: V3C.ink) { shift(-1) }.disabled(!canGo(-1)).opacity(canGo(-1) ? 1 : 0.35).accessibilityLabel("Mois précédent")
                V3RoundButton(symbol: "chevron.right", tint: V3C.ink) { shift(1) }.disabled(!canGo(1)).opacity(canGo(1) ? 1 : 0.35).accessibilityLabel("Mois suivant")
            }
            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(["L", "M", "M", "J", "V", "S", "D"][i]).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    }
                }.accessibilityHidden(true)
                VStack(spacing: 6) { ForEach(weeks, id: \.first) { row($0) } }.id(monthTitle).transition(.opacity)
                legend
            }.padding(10).v3Card()
        }
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { g in
            if abs(g.translation.width) > 60 && abs(g.translation.width) > abs(g.translation.height) * 1.5 { shift(g.translation.width < 0 ? 1 : -1) }
        })
    }

    /// Une semaine. Validée, elle est entourée d'un léger contour orange.
    private func row(_ week: [Date]) -> some View {
        let ok = fw.valid(week), shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return HStack(spacing: 0) { ForEach(week, id: \.self) { cell($0, ok: ok) } }
            .padding(.vertical, 2)
            .background(shape.fill(Color.orange.opacity(ok ? 0.07 : 0)))
            .overlay(shape.strokeBorder(Color.orange.opacity(ok ? 0.5 : 0), lineWidth: 1.5).allowsHitTesting(false))
    }

    private func cell(_ day: Date, ok: Bool) -> some View {
        let kinds = fw.info(day)?.k ?? [], lit = fw.count(day) > 0
        let others = ["run", "bike"].filter { fw.gymOnly && kinds.contains($0) }
        let inMonth = cal.isDate(day, equalTo: month, toGranularity: .month), today = cal.isDateInToday(day), sel = cal.isDate(day, inSameDayAs: selected)
        let future = day > Date()
        return Button { Haptic.select(); withAnimation(V3Motion.touch) { selected = day } } label: {
            VStack(spacing: 1) {
                Text("\(cal.component(.day, from: day))").font(.footnote.weight(today || sel ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(today ? V3C.accentSoft : V3C.ink.opacity(future ? 0.45 : 1))
                ZStack {
                    if lit { Text("🔥").font(.system(size: 20)) }
                    else if !others.isEmpty { HStack(spacing: 3) { ForEach(others, id: \.self) { dot($0) } } }
                }.frame(height: 24)
                .overlay(alignment: .bottomTrailing) { if lit, let o = others.first { dot(o).offset(x: 6, y: -1) } }
            }
            .frame(maxWidth: .infinity).frame(height: 50)
            .background { if sel { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(V3C.ink.opacity(0.12)).padding(.horizontal, 3) } }
            .opacity(inMonth ? 1 : 0.35).contentShape(Rectangle())
        }.buttonStyle(.plain)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Self.fr)) + (kinds.isEmpty ? "" : ", entraînement fait") + (ok ? ", semaine validée" : ""))
        .accessibilityAddTraits(sel ? .isSelected : [])
    }
    private func dot(_ k: String) -> some View { Circle().fill(V3CalendarBody.color(k)).frame(width: 7, height: 7) }

    private var legend: some View {
        HStack(spacing: 14) {
            HStack(spacing: 4) { Text("🔥"); Text(fw.gymOnly ? "Muscu" : "Séance") }
            HStack(spacing: 5) { RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.orange.opacity(0.7), lineWidth: 1.5).frame(width: 18, height: 11); Text("Semaine validée") }
            if fw.gymOnly && d.hasRun { HStack(spacing: 5) { dot("run"); Text("Course") } }
            if fw.gymOnly && d.hasBike { HStack(spacing: 5) { dot("bike"); Text("Vélo") } }
        }.font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 6).accessibilityElement(children: .combine)
    }

    // MARK: Le jour choisi

    private var dayList: some View {
        let info = fw.info(selected), names = info?.n ?? []
        let title = selected.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Self.fr))
        return VStack(alignment: .leading, spacing: 10) {
            V3Section(title.prefix(1).uppercased() + title.dropFirst())
            if names.isEmpty {
                Text(selected > Date() ? "Ce jour n'est pas encore arrivé." : cal.isDateInToday(selected) ? "Pas encore d'activité aujourd'hui." : "Aucune activité ce jour-là.")
                    .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(16).v3Card()
            } else {
                V3Group {
                    ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                        if i > 0 { V3Divider(inset: 62) }
                        let id = at(info?.i, i), kind = at(info?.k, i)
                        Button { Haptic.select(); detail = IDBox(id: id) } label: {
                            V3Row(leading: V3Badge(Fmt.emoji(kind.isEmpty ? "gym" : kind)), title: name, subtitle: at(info?.s, i), chevron: !id.isEmpty)
                        }.buttonStyle(V3PressStyle()).disabled(id.isEmpty)
                    }
                }
            }
        }.animation(V3Motion.pass, value: selected)
    }
    private func at(_ list: [String]?, _ i: Int) -> String { guard let list, i < list.count else { return "" }; return list[i] }

    // MARK: Changer de mois

    private var monthTitle: String { let t = month.formatted(.dateTime.month(.wide).year().locale(Self.fr)); return t.prefix(1).uppercased() + t.dropFirst() }
    /// Du mois de la première séance connue jusqu'au mois en cours.
    private func canGo(_ n: Int) -> Bool {
        guard let to = cal.date(byAdding: .month, value: n, to: month) else { return false }
        let key = String(V3FlameWeeks.key(to).prefix(7))
        if n > 0 { return key <= String(V3FlameWeeks.key(Date()).prefix(7)) }
        guard let first = d.cal.filter({ !$0.value.k.isEmpty }).keys.min() else { return false }
        return key >= String(first.prefix(7))
    }
    private func shift(_ n: Int) {
        guard canGo(n), let to = cal.date(byAdding: .month, value: n, to: month) else { return }
        Haptic.select()
        withAnimation(V3Motion.pass) { month = to }
    }
}
