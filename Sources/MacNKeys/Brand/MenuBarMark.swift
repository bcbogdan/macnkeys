import AppKit

/// The brand mark reduced to what survives at menu bar size: the bowl, one macaroni and the n keycap.
enum MenuBarMark {
    static let size = NSSize(width: 20, height: 18)

    /// Drawn on demand, so it is sharp at any display scale.
    static func image(accessibilityDescription: String) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(isRetina: abs(context.userSpaceToDeviceSpaceTransform.a) > 1.5, in: context)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    /// A tilted keycap blurs without Retina pixels, so there it stands upright and the n covers whole points.
    private static func draw(isRetina: Bool, in context: CGContext) {
        let tilt = CGAffineTransform(translationX: 13, y: 7).rotated(by: isRetina ? -12 * .pi / 180 : 0)

        // Clearing the gaps inside a layer leaves whatever is behind the image alone.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        context.addPath(macaroni)
        context.setLineWidth(4)
        context.strokePath()

        fill(bowl, clearingAround: 1, in: context)
        fill(keycap(tilt), clearingAround: 1, in: context)

        context.setBlendMode(.clear)
        context.setLineCap(isRetina ? .round : .butt)
        context.addPath(isRetina ? legend(tilt) : squareLegend(tilt))
        context.setLineWidth(isRetina ? 1.7 : 2)
        context.strokePath()
        context.endTransparencyLayer()
    }

    private static func fill(_ path: CGPath, clearingAround gap: CGFloat, in context: CGContext) {
        context.setBlendMode(.clear)
        context.addPath(path)
        context.setLineWidth(gap * 2)
        context.drawPath(using: .fillStroke)
        context.setBlendMode(.normal)
        context.addPath(path)
        context.fillPath()
    }

    private static let macaroni: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 4, y: 12))
        path.addCurve(to: CGPoint(x: 5.5, y: 3), control1: CGPoint(x: 2.25, y: 8), control2: CGPoint(x: 2.75, y: 4.5))
        return path
    }()

    private static let bowl: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 1, y: 10))
        path.addCurve(to: CGPoint(x: 19, y: 10), control1: CGPoint(x: 5, y: 13), control2: CGPoint(x: 15, y: 13))
        path.addArc(tangent1End: CGPoint(x: 19, y: 18), tangent2End: CGPoint(x: 10, y: 18), radius: 6)
        path.addArc(tangent1End: CGPoint(x: 1, y: 18), tangent2End: CGPoint(x: 1, y: 10), radius: 6)
        path.closeSubpath()
        return path
    }()

    private static func keycap(_ tilt: CGAffineTransform) -> CGPath {
        var tilt = tilt
        return CGPath(
            roundedRect: CGRect(x: -5, y: -5, width: 10, height: 10),
            cornerWidth: 2.25,
            cornerHeight: 2.25,
            transform: &tilt
        )
    }

    private static func legend(_ tilt: CGAffineTransform) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -2, y: -2.1), transform: tilt)
        path.addLine(to: CGPoint(x: -2, y: 2.3), transform: tilt)
        path.move(to: CGPoint(x: -2, y: 0), transform: tilt)
        path.addCurve(
            to: CGPoint(x: 2, y: 0),
            control1: CGPoint(x: -2, y: -2.9),
            control2: CGPoint(x: 2, y: -2.9),
            transform: tilt
        )
        path.addLine(to: CGPoint(x: 2, y: 2.3), transform: tilt)
        return path
    }

    private static func squareLegend(_ tilt: CGAffineTransform) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -2, y: -3), transform: tilt)
        path.addLine(to: CGPoint(x: -2, y: 3), transform: tilt)
        path.move(to: CGPoint(x: -2, y: -2), transform: tilt)
        path.addLine(to: CGPoint(x: 0.25, y: -2), transform: tilt)
        path.addQuadCurve(to: CGPoint(x: 2, y: -0.25), control: CGPoint(x: 2, y: -2), transform: tilt)
        path.addLine(to: CGPoint(x: 2, y: 3), transform: tilt)
        return path
    }
}
