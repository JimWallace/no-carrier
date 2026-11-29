import SwiftGodot

/// A card's picture, drawn through `res://shaders/card_art.gdshader`: a
/// greyscale picture on a green monitor, decrypted by glyph rain when the
/// card arrives. The pictures are in `res://art/<deck>/`, one per card id;
/// a card without one shows rain that never settles.
///
/// Each card gets its own copy of `res://shaders/card_art.tres`, made by
/// Godot's `duplicate()`. A `ShaderMaterial()` built in Swift leaked one
/// material per card on every redraw.
@Godot
final class CardArtView: TextureRect {
    /// Where a deck's pictures are, in the order to look.
    enum Deck {
        case contract, breach

        var folders: [String] {
            switch self {
            case .contract: ["cards"]
            // A breach card that shares a contract card's id and idea uses
            // its picture.
            case .breach: ["breach", "cards"]
            }
        }
    }

    /// Seconds after arriving when the rain has settled and the reveal stops
    /// counting. It must stay above the shader's `SETTLE_END`.
    private static let settled = 3.0
    /// Pixels per glyph cell (across, down) and per scanline.
    private static var cell: Vector2 { Vector2(x: 4, y: 6) }
    private static let scanline: Float = 2

    private var elapsed = 0.0
    private var frozen = false
    private var shader: ShaderMaterial?

    /// The picture for `cardID`, `size` pixels. `arriving` plays the glyph
    /// rain first; `seed` varies the rain between cards. `frozenAt` holds
    /// the reveal at that many seconds after arriving, for the gallery.
    static func make(
        cardID: String, deck: Deck = .contract, size: Vector2, arriving: Bool, dimmed: Bool, seed: Int,
        frozenAt: Double? = nil
    ) -> CardArtView {
        let view = CardArtView()
        view.customMinimumSize = size
        view.expandMode = .ignoreSize
        // Covered: a window wider than the picture crops it rather than
        // squashing it.
        view.stretchMode = .keepAspectCovered
        view.mouseFilter = .ignore
        let picture = deck.folders.lazy
            .map { "res://art/\($0)/\(cardID).png" }
            .first { ResourceLoader.exists(path: $0) }
            .flatMap { ResourceLoader.load(path: $0) as? Texture2D }
        // A card with no picture still needs a texture for the shader to
        // draw on: the glyph atlas, which the shader then ignores.
        view.texture = picture ?? ResourceLoader.load(path: "res://art/glyphs.png") as? Texture2D
        view.elapsed = frozenAt ?? (arriving ? 0 : settled)
        view.frozen = frozenAt != nil
        let base = ResourceLoader.load(path: "res://shaders/card_art.tres") as? ShaderMaterial
        if let material = base?.duplicate() as? ShaderMaterial {
            material.setShaderParameter(param: "seed", value: Variant(Double(abs(seed) % 97)))
            material.setShaderParameter(param: "dim", value: Variant(dimmed ? 1.0 : 0.0))
            material.setShaderParameter(param: "no_picture", value: Variant(picture == nil))
            let cells = Vector2(x: (size.x / cell.x).rounded(.down), y: (size.y / cell.y).rounded(.down))
            material.setShaderParameter(param: "cells", value: Variant(cells))
            material.setShaderParameter(param: "lines", value: Variant(Double((size.y / scanline).rounded(.down))))
            view.material = material
            view.shader = material
        }
        view.updateReveal()
        return view
    }

    override func _ready() {
        setProcess(enable: !frozen && elapsed < Self.settled)
    }

    override func _process(delta: Double) {
        elapsed += delta
        updateReveal()
        if elapsed >= Self.settled { setProcess(enable: false) }
    }

    private func updateReveal() {
        shader?.setShaderParameter(param: "reveal", value: Variant(elapsed >= Self.settled ? 100.0 : elapsed))
    }
}
