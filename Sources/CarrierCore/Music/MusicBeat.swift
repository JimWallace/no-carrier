/// The drum pattern a style plays once the beat is in.
public enum MusicBeat: String, Codable, Sendable, Equatable, CaseIterable {
    /// A heartbeat while calm, four on the floor from the style's floor
    /// stress, the snare on beat 3 then on 2 and 4.
    case standard
    /// Heavy and slow: the snare on beat 3 only, the kick around it.
    case halftime
    /// Metal: four on the floor while calm, then the kick on every 16th
    /// (a double bass drum) from the floor stress, the snare on 2 and 4.
    case double
    /// A band's drummer: kick and snare on 2 and 4 with a kit that has body,
    /// a crash at each phrase, and a tom fill closing every 8th bar.
    case rock
}
