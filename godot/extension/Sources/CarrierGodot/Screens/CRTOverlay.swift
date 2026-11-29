import SwiftGodot

/// The phosphor screen over the whole window: thin scan lines, a faint
/// glow round bright text and a slow roll bar (`res://shaders/crt.gdshader`).
/// It sits on its own canvas layer above every screen and ignores the
/// mouse. `--no-crt` leaves it off.
enum CRTOverlay {
    static let shaderPath = "res://shaders/crt.gdshader"

    static func attach(to node: Node) {
        guard let shader = ResourceLoader.load(path: shaderPath) as? Shader else {
            GD.printErr("NO CARRIER: no CRT shader at \(shaderPath); the screen is drawn without it")
            return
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
    }
}
