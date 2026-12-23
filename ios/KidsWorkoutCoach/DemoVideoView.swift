import ImageIO
import SwiftUI

/// The drawn character that shows the moves. The boy's GIFs sit at the top of
/// moves/; every other skin has its own folder there.
enum Skin: String, CaseIterable, Identifiable {
    case boy, princess, puppy, lizard

    static let key = "kids-skin"
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var folder: String { self == .boy ? "moves" : "moves/\(rawValue)" }
}

/// The drawn, looping demo of one move.
struct DemoView: View {
    let moveID: String
    let title: String
    @AppStorage(Skin.key) private var skin = Skin.boy

    static func url(for moveID: String, skin: Skin = .boy) -> URL? {
        Bundle.main.url(forResource: moveID, withExtension: "gif", subdirectory: skin.folder)
    }

    var body: some View {
        if let url = Self.url(for: moveID, skin: skin) {
            AnimatedGIF(url: url)
                .id(url)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 360)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement()
                .accessibilityLabel("Cartoon demo: \(title)")
        }
    }
}

/// ImageIO decodes one frame at a time, so a long loop stays small in memory.
private struct AnimatedGIF: UIViewRepresentable {
    let url: URL

    final class Coordinator { var stopped = false }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        let coordinator = context.coordinator
        CGAnimateImageAtURLWithBlock(url as CFURL, nil) { [weak view] _, image, stop in
            guard let view, !coordinator.stopped else { stop.pointee = true; return }
            view.image = UIImage(cgImage: image)
        }
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {}

    static func dismantleUIView(_ view: UIImageView, coordinator: Coordinator) { coordinator.stopped = true }
}
