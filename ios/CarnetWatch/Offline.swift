import Foundation

extension WorkoutState {
    mutating func focus(_ i: Int) {
        guard let p = current, p.ex.indices.contains(i) else { return }
        let e = p.ex[i]
        let j = e.sets.firstIndex { !$0.ok }
        exIndex = i + 1
        exCount = p.ex.count
        exercise = e.n
        setCount = e.sets.count
        setIndex = j.map { $0 + 1 } ?? setCount
        exDone = j == nil
        kg = j.map { e.sets[$0].kg } ?? ""
        reps = j.map { e.sets[$0].r } ?? ""
        restFor = e.rest
        total = p.ex.reduce(0) { $0 + $1.sets.count }
        done = p.ex.reduce(0) { $0 + $1.sets.filter(\.ok).count }
        next = p.ex.dropFirst(i + 1).first(where: { !$0.skipped && $0.sets.contains { !$0.ok } })?.n
    }

    mutating func record(_ event: WristEvent) {
        if event.action == "fuel" {
            fuel?.record(event.what ?? "", k: event.k, n: event.n, at: event.at)
            return
        }
        var keep = fuel
        if event.action == "start", let plan = event.plan {
            self = WorkoutState(active: true, owner: event.owner, workoutID: event.id,
                                plans: plans, current: plan, session: plan.name, start: event.at, fuel: keep)
            focus(0)
            return
        }
        guard workoutID == event.id else { return }
        if event.action == "finish" || event.action == "discard" {
            // Une séance de muscu finie : c'est l'heure des protéines, même sans l'iPhone.
            if event.action == "finish", !indoor { keep?.done = true }
            self = WorkoutState(active: false, discarded: event.action == "discard" ? event.id : nil, owner: owner, plans: plans, fuel: keep)
            return
        }
        if event.action == "plus15" || event.action == "skipRest" {
            applyLocally(event.action)
            return
        }
        guard var p = current, let i = event.index, p.ex.indices.contains(i) else { return }
        if event.action == "move" { focus(i); return }
        guard event.action == "validate", let j = event.row, p.ex[i].sets.indices.contains(j),
              !p.ex[i].sets[j].ok else { return }
        p.ex[i].sets[j].ok = true
        p.ex[i].sets[j].at = event.at
        p.ex[i].sets[j].kg = event.kg ?? ""
        p.ex[i].sets[j].r = event.reps ?? ""
        current = p
        let complete = p.ex[i].sets.allSatisfy(\.ok)
        let rest = complete ? p.exRest : (p.ex[i].sets[j].t == "e" ? min(60, p.ex[i].rest) : p.ex[i].rest)
        restTotal = rest
        restEnd = event.at + rest * 1000
        let order = Array(p.ex.indices.dropFirst(i + 1)) + Array(0...i)
        focus(complete ? order.first { !p.ex[$0].skipped && p.ex[$0].sets.contains { !$0.ok } } ?? i : i)
    }
}
