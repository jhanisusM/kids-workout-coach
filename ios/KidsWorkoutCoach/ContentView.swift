import AVFoundation
import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(CoachCore.self) private var core
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("voice") private var voiceOn = true
    @State private var voice = Voice()
    private let clock = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let snapshot = core.snapshot {
                if snapshot.isIdle {
                    StartView(snapshot: snapshot, voiceOn: $voiceOn)
                } else {
                    RunView(snapshot: snapshot)
                }
            } else {
                Text(core.loadError ?? "Loading").padding()
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(Theme.ink)
        .tint(Theme.accent)
        .preferredColorScheme(.light)
        .onReceive(clock) { _ in
            guard let s = core.snapshot, !s.isIdle, !s.isFinished else { return }
            core.act("tick")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { core.act("tick") }
        }
        .onChange(of: cue) { _, text in
            let running = core.snapshot.map { !$0.isIdle && !$0.isFinished } ?? false
            UIApplication.shared.isIdleTimerDisabled = running
            guard let text else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if voiceOn { voice.say(text) }
        }
    }

    /// What to say now. It changes only when the screen moves on.
    private var cue: String? {
        guard let s = core.snapshot, !s.isIdle, !s.isPaused, !s.isConfirmingEnd else { return nil }
        if s.isFinished { return "Workout complete. Great job!" }
        if s.isResting { return "\(s.restLabel). Up next, \(s.next?.name ?? "")." }
        guard let slot = s.current else { return nil }
        let left = Int(((s.remainingMs ?? 0) / 1000).rounded(.up))
        if slot.timed && left > 0 && left <= 3 { return "\(left)" }
        if slot.timed && slot.perSide && left <= slot.seconds / 2 { return "Switch sides." }
        return "\(slot.name). \(slot.label)."
    }
}

/// Reads the cues aloud, so a child does not have to read the screen.
final class Voice {
    private let speaker = AVSpeechSynthesizer()

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
    }

    func say(_ text: String) {
        speaker.stopSpeaking(at: .immediate)
        speaker.speak(AVSpeechUtterance(string: text))
    }
}
