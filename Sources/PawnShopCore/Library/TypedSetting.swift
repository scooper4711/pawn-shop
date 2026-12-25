/// The text of a setting's field while someone types in it. The setting changes only once the typing is finished, so
/// a half-typed model name or address is never used (R2.11).
public struct TypedSetting: Equatable, Sendable {
    public var text = ""
    /// The text as the field last showed or handed it on: what differs was typed since.
    private var settledText = ""

    public init() {}

    /// Puts the saved setting in the field.
    public mutating func show(_ setting: String) {
        text = setting
        settledText = setting
    }

    /// The text to save, once; nil when nothing was typed since, so leaving a field never writes over a setting that
    /// changed meanwhile.
    public mutating func takeChange() -> String? {
        guard text != settledText else { return nil }
        settledText = text
        return text
    }
}
