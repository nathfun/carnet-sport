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
        print("WristTests OK")
    }
}
