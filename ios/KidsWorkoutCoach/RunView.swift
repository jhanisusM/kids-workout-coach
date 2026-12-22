import SwiftUI

/// The exercise, rest and finish screens.
struct RunView: View {
    @Environment(CoachCore.self) private var core
    let snapshot: Snapshot

    private static let phases = ["warmup": "Warm-up", "main": "Main", "cooldown": "Cool-down"]

    var body: some View {
        if snapshot.isFinished { finish } else { run }
    }

    private var finish: some View {
        VStack(spacing: 16) {
            Text("★").font(.system(size: 120)).foregroundStyle(.orange)
            Text("Workout complete").font(.largeTitle.bold())
            Text("\(snapshot.completed) of \(snapshot.slots.count) moves done")
            Text("Total time \(Clock.countdown(snapshot.elapsedMs))").foregroundStyle(Theme.muted)
            Button("Done") { core.act("finishDone") }.buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
    }

    private var run: some View {
        let shown = snapshot.isResting ? snapshot.next : snapshot.current
        return ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text(Self.phases[shown?.phase ?? "main"] ?? "Main")
                    Spacer()
                    Text("\(min(snapshot.index + (snapshot.isResting ? 2 : 1), snapshot.slots.count)) of \(snapshot.slots.count)")
                }
                .font(.subheadline).foregroundStyle(Theme.muted)
                ProgressView(value: Double(snapshot.finishedCount), total: Double(max(snapshot.slots.count, 1)))

                Text(snapshot.isResting ? snapshot.restLabel : shown?.name ?? "")
                    .font(.title.bold()).multilineTextAlignment(.center).foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("run-title")
                Text(snapshot.isResting ? "Up next: \(shown?.name ?? "") · \(shown?.label ?? "")" : shown?.label ?? "")
                    .font(.headline).multilineTextAlignment(.center).foregroundStyle(Theme.accent)
                if snapshot.isResting || shown?.timed == true {
                    Text(Clock.countdown(snapshot.remainingMs ?? 0))
                        .font(.system(size: 88, weight: .heavy, design: .rounded)).monospacedDigit()
                }
                if snapshot.isPaused { Text("Paused").font(.headline).foregroundStyle(Theme.caution) }

                controls

                if !snapshot.isResting, let slot = shown {
                    Text(slot.note).multilineTextAlignment(.center)
                    if !slot.caution.isEmpty {
                        Text(slot.caution).font(.footnote).foregroundStyle(Theme.caution)
                            .padding(10).background(Theme.cautionSoft, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                if let slot = shown, let video = slot.videoID {
                    DemoVideoView(videoID: video, title: slot.name).id(video)
                }
            }
            .padding(16)
        }
        .alert("End this workout? Nothing is logged.", isPresented: .constant(snapshot.isConfirmingEnd)) {
            Button("Keep going", role: .cancel) { core.act("cancelEnd") }
            Button("Yes, end it", role: .destructive) { core.act("confirmEnd") }
        }
    }

    @ViewBuilder private var controls: some View {
        if snapshot.isPaused {
            Button("Resume") { core.act("resume") }.buttonStyle(PrimaryButtonStyle())
        } else if snapshot.isResting {
            Button("Skip rest") { core.act("skipRest") }.buttonStyle(PrimaryButtonStyle())
        } else {
            Button("Done") { core.act("done") }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("btn-done")
        }
        HStack(spacing: 8) {
            if !snapshot.isPaused {
                Button("Pause") { core.act("pause") }.buttonStyle(SecondaryButtonStyle())
            }
            if !snapshot.isPaused && !snapshot.isResting {
                Button("Skip") { core.act("skip") }.buttonStyle(SecondaryButtonStyle())
            }
            Button("End") { core.act("requestEnd") }.buttonStyle(SecondaryButtonStyle(tint: Theme.caution))
        }
    }
}
