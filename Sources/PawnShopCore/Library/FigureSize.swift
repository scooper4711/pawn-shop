/// How large a pawn cut from a PDF shows its figure (R2.5c), as a multiple of the size Paizo printed it at.
public enum FigureSize {
    public static let asPrinted = 1.0
    public static let smallest = 0.5
    /// The most that is kept. What a pawn shows ends sooner, where its figure reaches the pawn's edge
    /// (`PawnRenderer.largestFigureScale(of:)`).
    static let largestKept = 4.0

    /// `scale` in whole percents within what is kept, also for a number another version of the app wrote.
    public static func limited(_ scale: Double) -> Double {
        guard scale.isFinite else { return asPrinted }
        return min(max((scale * 100).rounded() / 100, smallest), largestKept)
    }

    /// The slider's place for `scale`, from 0 to 1: the smallest at the left, as printed in the middle, and `largest`
    /// at the right. With no room to grow, as printed is at the right.
    public static func position(of scale: Double, largest: Double) -> Double {
        guard largest > asPrinted else { return (min(scale, asPrinted) - smallest) / (asPrinted - smallest) }
        if scale <= asPrinted { return (scale - smallest) / (asPrinted - smallest) / 2 }
        return 0.5 + (min(scale, largest) - asPrinted) / (largest - asPrinted) / 2
    }

    /// The size at a place on the slider: the other way around.
    public static func scale(at position: Double, largest: Double) -> Double {
        guard largest > asPrinted else { return limited(smallest + position * (asPrinted - smallest)) }
        if position <= 0.5 { return limited(smallest + position * 2 * (asPrinted - smallest)) }
        return limited(asPrinted + (position - 0.5) * 2 * (largest - asPrinted))
    }
}
