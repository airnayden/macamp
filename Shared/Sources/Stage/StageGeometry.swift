// StageGeometry — where the MacAMP picture lies behind a screen.
import CoreGraphics

/// Where the picture sits in a window of a given size.
enum StageGeometry {
    /// Height over width of both pictures.
    static let aspect: CGFloat = 1024 / 1536

    /// Fills the window and is centred sideways. What does not fit in height is taken
    /// mostly from the bottom, so the bolt keeps its tip and the name stays in view.
    static func frame(in size: CGSize) -> CGRect {
        let width = max(size.width, size.height / aspect)
        let height = width * aspect
        return CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) * 0.24,
            width: width,
            height: height
        )
    }

    /// The part of the picture, in width, that a phone held upright shows: the bolt and the name.
    private static let uprightShare: CGFloat = 545 / 1536

    /// For a phone held upright. Filling it would leave neither the bolt nor the name whole, so
    /// the picture hangs from the top and what is left below it is dark water.
    static func uprightFrame(in size: CGSize) -> CGRect {
        let width = min(size.width / uprightShare, size.height / aspect)
        return CGRect(x: size.width / 2 - width * 0.52, y: 0, width: width, height: width * aspect)
    }

    /// Upright on a phone; filling the screen on an iPad and on a phone lying on its side.
    static func phoneFrame(in size: CGSize) -> CGRect {
        size.height > size.width * 1.4 ? uprightFrame(in: size) : frame(in: size)
    }
}
