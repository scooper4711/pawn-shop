import CoreGraphics

/// How a picture sits in a frame (#21, in the shape of tabletop-kit#27, where it moves when a second app needs it):
/// its size, from fitting the whole picture (0) through filling the frame (1) to zooming in past that, and where it
/// sits, as a fraction of the room it has to move on each axis. Sizes, rects and points only, no app types.
public struct ArtFraming: Codable, Hashable, Sendable {
    /// The whole picture shows, with free space around it.
    public static let fit: CGFloat = 0
    /// The picture covers the frame; what overflows is cut off.
    public static let fill: CGFloat = 1
    /// The furthest zoom: twice the size that fills the frame.
    public static let maximumScale: CGFloat = 2

    public var scale: CGFloat
    /// (0.5, 0.5) centers the picture; 0 and 1 put an edge of it against the frame's.
    public var focus: CGPoint

    public init(scale: CGFloat, focus: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
        self.scale = scale
        self.focus = focus
    }

    /// True when `scale` is nearer filling than fitting: the end an app that knows only the two shows.
    public static func isNearerFill(_ scale: CGFloat) -> Bool {
        scale >= (fit + fill) / 2
    }

    /// Where a picture of `imageSize` goes in `frame`: between the fitting and the filling size for a scale up to
    /// 1, the filling size times the scale beyond, placed by `focus` within its overflow or free space.
    public func rect(for imageSize: CGSize, in frame: CGRect) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return frame }
        let widthScale = frame.width / imageSize.width, heightScale = frame.height / imageSize.height
        let fitting = min(widthScale, heightScale), filling = max(widthScale, heightScale)
        let clampedScale = min(max(scale, Self.fit), Self.maximumScale)
        let factor = clampedScale <= Self.fill ? fitting + (filling - fitting) * clampedScale : filling * clampedScale
        let size = CGSize(width: imageSize.width * factor, height: imageSize.height * factor)
        let clamped = CGPoint(x: min(max(focus.x, 0), 1), y: min(max(focus.y, 0), 1))
        return CGRect(x: frame.minX - (size.width - frame.width) * clamped.x,
                      y: frame.minY - (size.height - frame.height) * clamped.y, width: size.width, height: size.height)
    }
}
