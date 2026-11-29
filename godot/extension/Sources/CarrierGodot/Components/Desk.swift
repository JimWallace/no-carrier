import Foundation
import SwiftGodot

/// The planning desk's look (decisions.md, "The map is a planning desk"):
/// dark wood under a lamp, paper, ink, pencil and red marker, and three
/// faces from `res://fonts`. The map uses it so that it looks nothing like
/// the breach, which keeps `Phosphor`.
enum Desk {
    static var wood: Color { Color(r: 0.22, g: 0.13, b: 0.07, a: 1) }
    static var woodDark: Color { Color(r: 0.11, g: 0.07, b: 0.04, a: 1) }
    static var paper: Color { Color(r: 0.95, g: 0.96, b: 0.93, a: 1) }
    static var paperBar: Color { Color(r: 0.86, g: 0.92, b: 0.85, a: 1) }
    static var fax: Color { Color(r: 0.95, g: 0.92, b: 0.84, a: 1) }
    static var sticky: Color { Color(r: 1.00, g: 0.92, b: 0.42, a: 1) }
    static var highlighter: Color { Color(r: 1.00, g: 0.96, b: 0.55, a: 1) }
    static var ink: Color { Color(r: 0.15, g: 0.15, b: 0.20, a: 1) }
    static var pen: Color { Color(r: 0.13, g: 0.19, b: 0.33, a: 1) }
    static var pencil: Color { Color(r: 0.36, g: 0.36, b: 0.38, a: 1) }
    static var marker: Color { Color(r: 0.77, g: 0.13, b: 0.16, a: 1) }
    static var lamp: Color { Color(r: 1.00, g: 0.77, b: 0.47, a: 1) }
    static var cream: Color { Color(r: 0.94, g: 0.87, b: 0.75, a: 1) }
    static var led: Color { Color(r: 1.00, g: 0.24, b: 0.18, a: 1) }
    static var ledAmber: Color { Color(r: 1.00, g: 0.69, b: 0.18, a: 1) }
    static var ledGreen: Color { Color(r: 0.35, g: 0.95, b: 0.45, a: 1) }
    static var ledOff: Color { Color(r: 0.23, g: 0.07, b: 0.06, a: 1) }
    static var plastic: Color { Color(r: 0.13, g: 0.13, b: 0.14, a: 1) }

    /// The bundled faces: handwriting, a typewriter and a felt marker.
    enum Face: String {
        case hand = "Caveat"
        case typewriter = "Special_Elite"
        case felt = "Permanent_Marker"
    }

    /// A bundled face, or a system face when the file is missing.
    static func font(_ face: Face) -> Font {
        let path = "res://fonts/\(face.rawValue).woff2"
        if let font = ResourceLoader.load(path: path) as? FontFile { return font }
        let file = FontFile()
        if file.loadDynamicFont(path: path) == .ok { return file }
        GD.printErr("NO CARRIER: no font at \(path); the desk uses a system face")
        let fallback = SystemFont()
        fallback.fontNames = PackedStringArray(["DejaVu Serif", "serif"])
        return fallback
    }

    /// The dot-matrix printer: a system Courier where there is one.
    static func printer() -> Font {
        system(["Courier New", "Courier 10 Pitch", "Courier", "Liberation Mono", "monospace"])
    }

    /// The LED and LCD faces of the clock and the scanner.
    static func mono() -> Font {
        system(["DejaVu Sans Mono", "Menlo", "monospace"])
    }

    private static func system(_ names: [String]) -> Font {
        let font = SystemFont()
        font.fontNames = PackedStringArray(names)
        return font
    }

    static func label(_ text: String, font: Font, size: Int32, color: Color) -> Label {
        let label = Label()
        label.text = text
        label.addThemeFontOverride(name: "font", font: font)
        label.addThemeFontSizeOverride(name: "font_size", fontSize: size)
        label.addThemeColorOverride(name: "font_color", color: color)
        label.mouseFilter = .ignore
        return label
    }

    /// A sheet of paper or a plastic case, with a soft shadow on the desk.
    static func sheet(_ fill: Color, radius: Int32 = 0, shadow: Int32 = 16, border: Color? = nil) -> StyleBoxFlat {
        let style = StyleBoxFlat()
        style.bgColor = fill
        style.setCornerRadiusAll(radius: radius)
        style.shadowColor = Color(r: 0, g: 0, b: 0, a: 0.5)
        style.shadowSize = shadow
        style.shadowOffset = Vector2(x: 0, y: Float(shadow) / 2)
        if let border {
            style.borderColor = border
            style.setBorderWidthAll(width: 2)
        }
        return style
    }

    /// A panel at `position` with `size`, turned by `degrees` about its
    /// centre, as things lie on a real desk.
    static func place(_ control: Control, at position: Vector2, size: Vector2, degrees: Double = 0) {
        control.setPosition(position)
        control.setSize(size)
        control.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        control.rotation = degrees * Double.pi / 180
    }

    static func panel(_ fill: Color, radius: Int32 = 0, shadow: Int32 = 16) -> Panel {
        let panel = Panel()
        panel.addThemeStyleboxOverride(name: "panel", stylebox: sheet(fill, radius: radius, shadow: shadow))
        panel.mouseFilter = .ignore
        return panel
    }

    /// A gradient picture: `radial` from the centre, else left to right.
    static func gradient(
        _ stops: [(Double, Color)], radial: Bool, repeating: Bool = false, to: Vector2? = nil
    )
        -> GradientTexture2D
    {
        let gradient = Gradient()
        gradient.offsets = PackedFloat32Array(stops.map { Float($0.0) })
        gradient.colors = PackedColorArray(stops.map(\.1))
        let texture = GradientTexture2D()
        texture.gradient = gradient
        texture.width = 256
        texture.height = 256
        if radial {
            texture.fill = .radial
            texture.fillFrom = Vector2(x: 0.5, y: 0.5)
            texture.fillTo = Vector2(x: 1, y: 0.5)
        } else {
            texture.fill = .linear
            texture.fillFrom = Vector2(x: 0, y: 0)
            texture.fillTo = to ?? Vector2(x: 1, y: 0)
        }
        if repeating { texture.repeat = .repeat }
        return texture
    }

    static func picture(_ texture: Texture2D) -> TextureRect {
        let rect = TextureRect()
        rect.texture = texture
        rect.expandMode = .ignoreSize
        rect.stretchMode = .scale
        rect.mouseFilter = .ignore
        return rect
    }

    /// The theme on the desk: handwriting by default, paper tooltips.
    static func theme() -> Theme {
        let theme = Theme()
        theme.defaultFont = font(.hand)
        theme.defaultFontSize = 24
        theme.setColor(name: "font_color", themeType: "Label", color: pen)
        theme.setStylebox(
            name: "panel", themeType: "TooltipPanel", texture: sheet(paper, radius: 2, shadow: 8, border: ink))
        theme.setFont(name: "font", themeType: "TooltipLabel", font: printer())
        theme.setFontSize(name: "font_size", themeType: "TooltipLabel", fontSize: 16)
        theme.setColor(name: "font_color", themeType: "TooltipLabel", color: ink)
        return theme
    }

    /// A paper tag to press: WAIT, JACK OUT. Deliberately not
    /// `Phosphor.button`: the desk must look nothing like the breach.
    static func tag(_ text: String, fill: Color, action: @escaping () -> Void) -> Button {
        let button = Button()
        button.text = text
        button.addThemeFontOverride(name: "font", font: font(.hand))
        button.addThemeFontSizeOverride(name: "font_size", fontSize: 28)
        for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"] {
            button.addThemeColorOverride(name: StringName(state), color: pen)
        }
        button.addThemeStyleboxOverride(name: "normal", stylebox: sheet(fill, radius: 3, shadow: 10))
        button.addThemeStyleboxOverride(name: "hover", stylebox: sheet(highlighter, radius: 3, shadow: 14))
        button.addThemeStyleboxOverride(name: "pressed", stylebox: sheet(highlighter, radius: 3, shadow: 4))
        button.addThemeStyleboxOverride(name: "focus", stylebox: StyleBoxEmpty())
        button.pressed.connect(action)
        return button
    }

    /// A hand-drawn loop round a box, for the marker: an ellipse with a
    /// little wobble, closed with an overshoot. No randomness: the same box
    /// always gets the same loop.
    static func loop(around center: Vector2, radius: Vector2, color: Color, width: Double = 4) -> Line2D {
        let line = Line2D()
        let steps = 48
        for step in 0...(steps + 4) {
            let angle = Double(step) / Double(steps) * 2 * Double.pi - 0.4
            let wobble = 1 + 0.05 * sin(Double(step) * 1.7)
            line.addPoint(
                position: center
                    + Vector2(
                        x: Float(cos(angle) * Double(radius.x) * wobble),
                        y: Float(sin(angle) * Double(radius.y) * wobble)))
        }
        line.width = width
        line.defaultColor = color
        line.jointMode = .round
        line.beginCapMode = .round
        line.endCapMode = .round
        return line
    }
}
