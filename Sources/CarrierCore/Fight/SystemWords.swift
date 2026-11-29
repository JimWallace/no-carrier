/// The fixed words of the system readouts, shared by every frontend.
public enum SystemWords {
    public static let filtered = "FILTERED"
    public static let open = "OPEN"
    public static let down = "DOWN"
    public static let user = "USER"
    /// A flavor line's `{user}` on a machine with no users.
    public static let unknownUser = "OPERATOR"
}
