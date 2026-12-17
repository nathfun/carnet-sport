import Foundation
#if os(iOS) || os(watchOS)
import WidgetKit
#endif

struct Brief:Codable,Equatable {
    let next:String
    let at:Double?
    let flame:Int
    let volume:Int
    #if os(iOS) || os(watchOS)
    static let key="trainingBrief"
    static var group:String {
        let id=Bundle.main.bundleIdentifier ?? ""
        return id.hasPrefix("com.nathfun.carnettest") ? "group.com.nathfun.carnettest" : "group.com.nathfun.carnetsport"
    }
    static var storage:UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) != nil else { return nil }
        return UserDefaults(suiteName:group)
    }
    static func read()->Brief? {
        guard let data=storage?.data(forKey:key) else {return nil}
        return try? JSONDecoder().decode(Brief.self,from:data)
    }
    static func publish(_ value:Brief?) {
        guard let defaults=storage,read() != value else{return}
        if let value { defaults.set(try? JSONEncoder().encode(value),forKey:key) }
        else {defaults.removeObject(forKey:key)}
        WidgetCenter.shared.reloadTimelines(ofKind:"CarnetNext")
    }
    #endif
}
