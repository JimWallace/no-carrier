import SwiftGodot

/// Types text into labels as a live console does: a character at a time
/// behind a block cursor. It runs on frame time (`tick`), so a fixed-rate
/// recording types the same way every time.
final class Console {
    private struct Job {
        let label: Label
        let text: String
        let start: Double
    }

    /// Characters a second.
    static let speed = 45.0
    /// The pause between one line and the next.
    static let gap = 0.05

    private var jobs: [Job] = []
    private var time = 0.0

    /// Forgets every line: the screen they were on is gone.
    func clear() {
        jobs.removeAll()
        time = 0
    }

    /// Types `rows` one after another from `delay` seconds on, each value
    /// and then its effect. Blank until its turn.
    func type(_ rows: [BreachRigPanels.Row], after delay: Double) {
        var start = time + delay
        for row in rows {
            for (label, text) in [(row.value, row.valueText), (row.effect, row.effectText)] where !text.isEmpty {
                label.text = ""
                jobs.append(Job(label: label, text: text, start: start))
                start += Double(text.count) / Self.speed
            }
            start += Self.gap
        }
    }

    func tick(_ delta: Double) {
        time += delta
        jobs.removeAll { job in
            let shown = Int((time - job.start) * Self.speed)
            if shown >= job.text.count {
                job.label.text = job.text
                return true
            }
            job.label.text = shown < 0 ? "" : String(job.text.prefix(shown)) + "\u{2588}"
            return false
        }
    }
}
