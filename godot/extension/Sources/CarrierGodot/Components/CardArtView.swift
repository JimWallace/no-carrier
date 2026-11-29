import SwiftGodot

/// A card's picture, drawn through `res://shaders/card_art.gdshader`: a
/// greyscale picture on a green monitor, decrypted by glyph rain when the
/// card arrives. The pictures are in `res://art/cards/`, one per card id;
/// a card without one shows rain that never settles.
///
/// Every card shares the material in `res://shaders/card_art.tres`, and
/// tells the shader its own settings through `selfModulate` (the shader
/// explains the channels). A material per card would leak: each redraw
/// builds new cards, and SwiftGodot keeps a reference to every resource
/// that Swift creates.
@Godot
final class CardArtView: TextureRect {
    static var size: Vector2 { Vector2(x: 184, y: 110) }
    /// Seconds after arriving when the rain has settled and the reveal stops
    /// counting. It must stay above the shader's `SETTLE_END` and below 4,
    /// since `updateModulate` sends the time divided by 4.
    private static let settled = 3.0

    private var elapsed = 0.0
    private var dimmed = false
    private var seed = 0.0
    private var frozen = false

    /// The picture for `cardID`. `arriving` plays the glyph rain first;
    /// `seed` varies the rain between cards. `frozenAt` holds the reveal at
    /// that many seconds after arriving, for the gallery.
    static func make(
        cardID: String, arriving: Bool, dimmed: Bool, seed: Int, frozenAt: Double? = nil
    ) -> CardArtView {
        let view = CardArtView()
        view.customMinimumSize = size
        view.expandMode = .ignoreSize
        view.stretchMode = .scale
        view.mouseFilter = .ignore
        view.material = ResourceLoader.load(path: "res://shaders/card_art.tres") as? Material
        let path = "res://art/cards/\(cardID).png"
        let picture = ResourceLoader.exists(path: path) ? ResourceLoader.load(path: path) as? Texture2D : nil
        // A card with no picture still needs a texture for the shader to
        // draw on: the glyph atlas, which the shader then ignores.
        view.texture = picture ?? ResourceLoader.load(path: "res://art/glyphs.png") as? Texture2D
        view.dimmed = dimmed
        view.seed = Double(abs(seed) % 97) / 194 + (picture == nil ? 0.5 : 0)
        view.elapsed = frozenAt ?? (arriving ? 0 : settled)
        view.frozen = frozenAt != nil
        view.updateModulate()
        return view
    }

    override func _ready() {
        setProcess(enable: !frozen && elapsed < Self.settled)
    }

    override func _process(delta: Double) {
        elapsed += delta
        updateModulate()
        if elapsed >= Self.settled { setProcess(enable: false) }
    }

    private func updateModulate() {
        let reveal = elapsed >= Self.settled ? 1 : elapsed / 4
        selfModulate = Color(r: Float(reveal), g: dimmed ? 1 : 0, b: Float(seed), a: 1)
    }
}
