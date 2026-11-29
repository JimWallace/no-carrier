public import CarrierCore

/// Where a bar falls in a phrase, for the beat: the drums groove, rest,
/// build back, or land on the drop.
public enum MusicSection: Sendable, Equatable {
    /// The drums play.
    case groove
    /// The first bar after a breakdown: the drums come back with a crash
    /// and a swell.
    case drop
    /// No drums: the arpeggio and the pads alone.
    case breakdown
    /// The end of a breakdown: a roll and a riser into the drop.
    case build
}

extension MusicPhrasing {
    /// The section of `bar` (counted from the start of the track) at
    /// `stress` (0 to 100).
    public func section(bar: Int, stress: Int) -> MusicSection {
        guard bars > 0, breakdownBars > 0, stress < breakdownsBelow else { return .groove }
        let place = bar % bars
        if place >= bars - buildBars { return .build }
        if place >= bars - breakdownBars { return .breakdown }
        // A drop needs a breakdown before it, so the track's first bar grooves.
        return place == 0 && bar > 0 ? .drop : .groove
    }
}
