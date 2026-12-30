/// Which hi-fi the app is built as: the colours are in ``HiFiColors``, this decides what
/// the parts are made of.
public enum HiFiLook: Sendable, Equatable, CaseIterable {
    /// Black or silver metal, black glass and neon.
    case neon
    /// A tube amplifier: dark metal between walnut cheeks, brass, lit dials and glowing wire.
    case tube
}
