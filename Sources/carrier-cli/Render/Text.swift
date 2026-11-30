/// Plain text layout for the dev tools' reports. The game itself is drawn by
/// the Godot frontend.
enum Text {
    /// The width the reports wrap to.
    static let width = 80

    /// Word-wraps `text` to `width`, breaking a word only when it is longer
    /// than a whole line.
    static func wrap(_ text: String, width: Int = width, indent: String = "") -> [String] {
        var lines: [String] = []
        var current = ""
        for word in text.split(separator: " ", omittingEmptySubsequences: false).map(String.init) {
            var piece = word
            while piece.count > width - indent.count {
                if !current.isEmpty {
                    lines.append(current)
                    current = ""
                }
                let room = width - indent.count
                lines.append(indent + piece.prefix(room))
                piece = String(piece.dropFirst(room))
            }
            let candidate = current.isEmpty ? (lines.isEmpty ? piece : indent + piece) : current + " " + piece
            if candidate.count > width {
                lines.append(current)
                current = indent + piece
            } else {
                current = candidate
            }
        }
        if !current.isEmpty || lines.isEmpty {
            lines.append(current)
        }
        return lines
    }
}
