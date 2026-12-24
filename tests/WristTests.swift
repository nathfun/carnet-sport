import Foundation

@main
struct WristTests {
    static func main() throws {
        let row = WristSet(kg: "55", r: "8", t: "", ok: false)
        let press = WristExercise(id: "a", n: "Presse", reps: "8", rest: 90, sets: [row,row], skipped: false)
        let plan = WristPlan(sid: "test", name: "Essai", ex: [press,press], exRest: 120)
        var s = WorkoutState(active: false, plans: [plan])
        s.record(WristEvent(owner: "", id: "1", action: "start", plan: plan))
        precondition(s.active && s.setIndex == 1 && s.total == 4)
        var event = WristEvent(owner: "", id: "1", action: "validate", index: 0, row: 0, kg: "60", reps: "9")
        s.record(event)
        s.record(event)
        precondition(s.done == 1 && s.setIndex == 2 && s.restTotal == 90)
        s.record(WristEvent(owner: "", id: "1", action: "plus15"))
        precondition(s.restTotal == 105)
        s.record(WristEvent(owner: "", id: "1", action: "skipRest"))
        precondition(s.restEnd == nil)
        event.row = 1
        s.record(event)
        precondition(s.done == 2 && s.exIndex == 2 && s.restTotal == 120)
        let data = try JSONEncoder().encode(s)
        precondition(WorkoutState.decode(data) == s)
        s.record(WristEvent(owner: "", id: "2", action: "finish"))
        precondition(s.active)
        s.record(WristEvent(owner: "", id: "1", action: "finish"))
        precondition(!s.active && s.plans == [plan])
        s.record(WristEvent(owner:"",id:"3",action:"start",plan:plan))
        s.record(WristEvent(owner:"",id:"3",action:"discard"))
        precondition(!s.active && s.discarded=="3" && s.plans == [plan])
        // Eau et collations, sans l'iPhone
        let today = WristFuel.key(Date()), now = Date().timeIntervalSince1970 * 1000
        let shake = WristTake(k: "post", n: "Whey", at: now - 1000, p: 24, st: 0)
        s = WorkoutState(active: false, plans: [plan], fuel: WristFuel(day: today, n: 1, goal: 10, base: 8, done: false, takes: [shake]))
        s.record(WristEvent(owner: "", id: "fuel", action: "fuel", what: "drink", n: 2))
        precondition(s.fuel?.n == 3 && s.fuel?.next(Date()) == nil)
        s.record(WristEvent(owner: "", id: "4", action: "start", plan: plan))
        s.record(WristEvent(owner: "", id: "4", action: "finish"))
        precondition(s.fuel?.n == 3 && s.fuel?.next(Date())?.k == "post")
        s.record(WristEvent(owner: "", id: "fuel", action: "fuel", what: "take", k: "post"))
        precondition(s.fuel?.next(Date()) == nil)
        let tomorrow = s.fuel?.on(Date().addingTimeInterval(26 * 3600))
        precondition(tomorrow?.n == 0 && tomorrow?.goal == 8 && tomorrow?.takes.isEmpty == true)
        precondition(WristFuel.liters(5) == "1,25" && WristFuel.liters(6) == "1,5" && WristFuel.liters(8) == "2")
        print("WristTests OK")
    }
}
