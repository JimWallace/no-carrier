import SwiftGodot

/// The phosphor screen over the whole window: thin scan lines, a faint
/// glow round bright text and a slow roll bar (`res://shaders/crt.gdshader`).
/// It sits on its own canvas layer above every screen and ignores the
/// mouse. `--no-crt` leaves it off.
enum CRTOverlay {
    static let shaderPath = "res://shaders/crt.gdshader"

    /// Adds the overlay and returns its layer, so a screen that is not a
    /// monitor (the planning desk) can hide it.
    @discardableResult
    static func attach(to node: Node) -> CanvasLayer? {
        guard let shader = ResourceLoader.load(path: shaderPath) as? Shader else {
            GD.printErr("NO CARRIER: no CRT shader at \(shaderPath); the screen is drawn without it")
            return nil
        }
        let material = ShaderMaterial()
        material.shader = shader
        let screen = ColorRect()
        screen.setAnchorsAndOffsetsPreset(.fullRect)
        screen.mouseFilter = .ignore
        screen.material = material
        let layer = CanvasLayer()
        layer.layer = 100
        layer.addChild(node: screen)
        node.addChild(node: layer)
        return layer
    }
}
