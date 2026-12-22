import SwiftUI

@main
struct KidsWorkoutCoachApp: App {
    @State private var core = CoachCore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(core)
                .tint(Theme.accent)
        }
    }
}
