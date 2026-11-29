import Foundation

/// Writes to standard output at once, unbuffered.
enum Output {
    static func write(_ text: String) {
        FileHandle.standardOutput.write(Data(text.utf8))
    }

    /// `lines`, one to a line, with a final newline.
    static func lines(_ lines: [String]) {
        write(lines.joined(separator: "\n") + "\n")
    }
}
