import SwiftUI

/// Pick an adventure and a level, then Start. Progress sits below.
struct StartView: View {
    @Environment(CoachCore.self) private var core
    let snapshot: Snapshot
    @Binding var voiceOn: Bool
    @AppStorage(Skin.key) private var skin = Skin.boy

    private var story: Story? { snapshot.themes.first { $0.id == snapshot.theme } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("Kids Workout ⭐️").font(.largeTitle.weight(.heavy)).foregroundStyle(Theme.accent)
                    .modifier(Pulse(scale: 1.04, seconds: 1.2))
                if let notice = snapshot.notice {
                    Text(notice).font(.footnote).foregroundStyle(Theme.caution)
                }
                themes
                buddies
                levels
                Button("Start") { core.act("start") }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("btn-start")
                    .modifier(Pulse(scale: 1.03))
                HStack {
                    Text("About \(snapshot.minutes) minutes").foregroundStyle(Theme.muted)
                    Spacer()
                    Button("New mix") { core.act("newMix") }
                }
                week
                grownUps
            }
            .padding(16)
        }
    }

    private var themes: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pick today's adventure").font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(Array(snapshot.themes.enumerated()), id: \.element.id) { index, theme in
                    let selected = theme.id == snapshot.theme
                    let look = Theme.adventures[index % Theme.adventures.count]
                    Button { core.act("setTheme", theme.id) } label: {
                        VStack(spacing: 4) {
                            Text(look.emoji).font(.largeTitle)
                                .scaleEffect(selected ? 1.25 : 1)
                                .animation(.spring(response: 0.3, dampingFraction: 0.4), value: selected)
                                .accessibilityHidden(true)
                            Text(theme.name).font(.subheadline.bold())
                            Text(theme.focus).font(.caption2)
                        }
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 108)
                        .padding(.horizontal, 6)
                        .background(look.color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(selected ? Theme.accent : .clear, lineWidth: 4))
                    }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Text(story?.intro ?? "").font(.footnote).foregroundStyle(Theme.muted)
        }
        .card()
    }

    private var buddies: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pick your buddy").font(.headline)
            HStack(spacing: 8) {
                ForEach(Skin.allCases) { one in
                    Button { skin = one } label: {
                        VStack(spacing: 4) {
                            if let url = DemoView.url(for: "standing-y-raises", skin: one),
                               let picture = UIImage(contentsOfFile: url.path) {
                                Image(uiImage: picture.images?.first ?? picture)
                                    .resizable().aspectRatio(1, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .accessibilityHidden(true)
                            }
                            Text(one.name).font(.caption.bold()).foregroundStyle(Theme.ink)
                        }
                        .padding(4)
                        .frame(maxWidth: .infinity)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(skin == one ? Theme.accent : .clear, lineWidth: 4))
                    }
                    .accessibilityIdentifier("skin-btn-\(one.rawValue)")
                    .accessibilityAddTraits(skin == one ? .isSelected : [])
                }
            }
        }
        .card()
    }

    private var levels: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Level").font(.headline)
            Picker("Level", selection: Binding(get: { snapshot.level }, set: { core.act("setLevel", $0) })) {
                ForEach(snapshot.levels) { level in
                    Text(level.locked ? "\(level.name) 🔒" : level.name).tag(level.id)
                }
            }
            .pickerStyle(.segmented)
            Text("\(snapshot.levelSessions) of \(snapshot.sessionsNeeded) workouts at this level")
                .font(.footnote).foregroundStyle(Theme.muted)
            if snapshot.canAdvance {
                Button("Grown-up: move up a level") { core.act("advance") }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .card()
    }

    private var week: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This week").font(.headline)
            HStack(spacing: 4) {
                ForEach(snapshot.week) { day in
                    VStack(spacing: 2) {
                        Text(day.weekday).font(.caption2)
                        Text("\(day.day)").font(.subheadline.bold())
                        Text(day.done ? "★" : " ").foregroundStyle(.orange)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(day.today ? Theme.today : Theme.line, lineWidth: day.today ? 2 : 1))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(day.weekday) \(day.day)\(day.done ? ", done" : "")")
                }
            }
        }
        .card()
    }

    private var grownUps: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("For grown-ups").font(.headline)
            ForEach(snapshot.safety, id: \.self) { Text("• \($0)").font(.footnote) }
            Toggle("Read moves aloud", isOn: $voiceOn)
            Text("Fun workout, not medical advice. No accounts, no tracking.")
                .font(.caption).foregroundStyle(Theme.muted)
        }
        .card()
    }
}
