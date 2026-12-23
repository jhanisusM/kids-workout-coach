import Foundation
import JavaScriptCore
import Observation

/// Runs the website's own workout code (session-engine.js, program.js and
/// app.js) in JavaScriptCore, so the app and the site share one move list,
/// one session clock, and one save format.
@MainActor
@Observable
final class CoachCore {
    /// The files copied from docs/ at build time, then the app's glue, in load order.
    static let scripts = ["session-engine", "program", "app", "bridge"]

    private(set) var snapshot: Snapshot?
    private(set) var loadError: String?

    @ObservationIgnored private let context: JSContext
    @ObservationIgnored private let bridge: JSValue?

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        let context = JSContext()!
        var firstError: String?
        context.exceptionHandler = { _, exception in
            let message = exception?.toString() ?? "unknown error"
            if firstError == nil { firstError = message }
            NSLog("KidsWorkoutCoach JS error: %@", message)
        }
        context.setObject(NativeStorage.make(in: context, defaults: defaults), forKeyedSubscript: "NativeStorage" as NSString)
        for name in Self.scripts {
            guard let url = bundle.url(forResource: name, withExtension: "js"),
                  let source = try? String(contentsOf: url, encoding: .utf8) else {
                firstError = firstError ?? "Missing \(name).js in the app bundle"
                continue
            }
            context.evaluateScript(source, withSourceURL: url)
        }
        let bridge = context.objectForKeyedSubscript("Bridge")
        self.context = context
        self.bridge = (bridge?.isObject ?? false) ? bridge : nil
        _ = self.bridge?.invokeMethod("boot", withArguments: [])
        self.loadError = firstError
        refresh()
    }

    /// One of bridge.js's actions, such as "start", "done" or "setTheme".
    func act(_ name: String, _ arg: Any? = nil) {
        _ = bridge?.invokeMethod("act", withArguments: arg.map { [name, $0] } ?? [name])
        refresh()
    }

    func refresh() {
        guard let json = bridge?.invokeMethod("snapshot", withArguments: [])?.toString(),
              let data = json.data(using: .utf8) else { return }
        do {
            let next = try JSONDecoder().decode(Snapshot.self, from: data)
            if next != snapshot { snapshot = next }
        } catch {
            loadError = "Could not read the workout: \(error)"
        }
    }
}

/// localStorage-like object for the shared code, backed by UserDefaults
/// under a "web." prefix.
enum NativeStorage {
    static let prefix = "web."

    static func make(in context: JSContext, defaults: UserDefaults) -> JSValue {
        let storage = JSValue(newObjectIn: context)!
        let getItem: @convention(block) (String) -> Any = { key in
            defaults.string(forKey: prefix + key) ?? NSNull()
        }
        let setItem: @convention(block) (String, String) -> Void = { key, value in
            defaults.set(value, forKey: prefix + key)
        }
        let removeItem: @convention(block) (String) -> Void = { key in
            defaults.removeObject(forKey: prefix + key)
        }
        storage.setObject(getItem, forKeyedSubscript: "getItem" as NSString)
        storage.setObject(setItem, forKeyedSubscript: "setItem" as NSString)
        storage.setObject(removeItem, forKeyedSubscript: "removeItem" as NSString)
        return storage
    }
}
