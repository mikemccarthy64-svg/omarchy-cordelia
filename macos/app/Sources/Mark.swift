// The Cordelia mark: a brain seen from above, in the stroke of the Seed Drill
// chevrons. It is our own drawing, the one in assets/cordelia-mark.svg.
//
// Apple's terms keep SF Symbols, and images confusingly like them, out of app
// icons and logos. So the app icon is drawn from this, and the menu bar shows
// the same mark where the Omarchy panel shows its brain.

import AppKit

/// The name the menu tree gives this mark, beside the SF Symbol names.
let MARK = "cordelia"

// The shape on a 32-unit grid with y running down, as the SVG has it: six
// arcs for the outline (two lobes a side at the front, and at the back one
// wide arc a side from the lower fold to where the hemispheres meet, in a dip
// at the fissure), a line for the fissure, and two folds a side that curl
// inwards from where the lobes meet.
private let GRID: CGFloat = 32
private let STROKE: CGFloat = 2.5

private struct Lobe {
    let centre: CGPoint
    let radius: CGFloat
    let from, to: CGPoint
    /// Each arc turns clockwise.
    var clockwise = true
}

/// Clockwise from the notch at the top: down the right side, up the left.
private let OUTLINE: [Lobe] = [
    Lobe(centre: CGPoint(x: 20.4, y: 8.6), radius: 4.9,
         from: CGPoint(x: 16, y: 6.444), to: CGPoint(x: 25.297, y: 8.766)),
    Lobe(centre: CGPoint(x: 24.1, y: 13), radius: 4.4,
         from: CGPoint(x: 25.297, y: 8.766), to: CGPoint(x: 27.01, y: 16.3)),
    Lobe(centre: CGPoint(x: 20.326, y: 19.358), radius: 7.35,
         from: CGPoint(x: 27.01, y: 16.3), to: CGPoint(x: 16, y: 25.3)),
    Lobe(centre: CGPoint(x: 11.674, y: 19.358), radius: 7.35,
         from: CGPoint(x: 16, y: 25.3), to: CGPoint(x: 4.99, y: 16.3)),
    Lobe(centre: CGPoint(x: 7.9, y: 13), radius: 4.4,
         from: CGPoint(x: 4.99, y: 16.3), to: CGPoint(x: 6.703, y: 8.766)),
    Lobe(centre: CGPoint(x: 11.6, y: 8.6), radius: 4.9,
         from: CGPoint(x: 6.703, y: 8.766), to: CGPoint(x: 16, y: 6.444)),
]

private let FISSURE = (CGPoint(x: 16, y: 6.444), CGPoint(x: 16, y: 25.3))

/// The folds of the left side, as cubic curves: start, two controls, end. The
/// right side is their mirror image.
private let FOLDS: [[CGPoint]] = [
    [CGPoint(x: 6.703, y: 8.766), CGPoint(x: 8.2, y: 9.8), CGPoint(x: 10.6, y: 10.2), CGPoint(x: 10.9, y: 12.6)],
    [CGPoint(x: 4.99, y: 16.3), CGPoint(x: 7, y: 16.4), CGPoint(x: 9.4, y: 16.6), CGPoint(x: 10.2, y: 18.9)],
]

/// Strokes the mark into `rect`, in the stroke colour that is set. `weight` is
/// the line's width on the 32-unit grid.
func strokeCordeliaMark(in rect: NSRect, weight: CGFloat = STROKE) {
    let scale = min(rect.width, rect.height) / GRID
    // A grid point in the view: the grid's y runs down, AppKit's runs up.
    func place(_ g: CGPoint) -> NSPoint {
        NSPoint(x: rect.minX + g.x * scale, y: rect.maxY - g.y * scale)
    }
    func mirror(_ g: CGPoint) -> CGPoint { CGPoint(x: GRID - g.x, y: g.y) }
    func angle(_ centre: NSPoint, _ p: NSPoint) -> CGFloat {
        atan2(p.y - centre.y, p.x - centre.x) * 180 / .pi
    }
    let path = NSBezierPath()
    path.lineWidth = weight * scale
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.move(to: place(OUTLINE[0].from))
    for lobe in OUTLINE {
        let centre = place(lobe.centre)
        path.appendArc(withCenter: centre, radius: lobe.radius * scale,
                       startAngle: angle(centre, place(lobe.from)),
                       endAngle: angle(centre, place(lobe.to)), clockwise: lobe.clockwise)
    }
    path.close()
    path.move(to: place(FISSURE.0))
    path.line(to: place(FISSURE.1))
    for fold in FOLDS {
        for side in [fold, fold.map(mirror)] {
            path.move(to: place(side[0]))
            path.curve(to: place(side[3]), controlPoint1: place(side[1]), controlPoint2: place(side[2]))
        }
    }
    path.stroke()
}

/// The mark as a menu bar image. It is a template, so the system colours it
/// for a light or a dark bar and dims it when the item is inactive.
func cordeliaMarkImage(points: CGFloat = 18) -> NSImage {
    let image = NSImage(size: NSSize(width: points, height: points), flipped: false) { rect in
        NSColor.black.setStroke()
        // A little heavier than on the grid, to sit with the bar's other icons.
        strokeCordeliaMark(in: rect, weight: 2.75)
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Cordelia"
    return image
}

/// The mark with a speech bubble at its top right corner, while messages wait for the
/// person (Panel.qml's bar mark). The mark draws a little smaller to give the bubble room,
/// and a clear ring keeps the two apart. A template image, as the mark is: the bar tints it.
/// The bubble is round, as the panel's is since 0404cf4 (its "chat" glyph, U+F0B79):
/// `message.fill`, not `bubble.left.fill`, which draws a rounded square.
func withBubble(_ mark: NSImage) -> NSImage {
    let bubble = NSImage(systemSymbolName: "message.fill", accessibilityDescription: nil)
    let image = NSImage(size: mark.size, flipped: false) { rect in
        mark.draw(in: NSRect(x: 0, y: 0, width: rect.width * 0.8, height: rect.height * 0.8))
        let side = rect.width * 0.5
        let badge = NSRect(x: rect.width - side, y: rect.height - side, width: side, height: side)
        NSGraphicsContext.current?.compositingOperation = .clear
        NSBezierPath(ovalIn: badge.insetBy(dx: -side * 0.12, dy: -side * 0.12)).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        bubble?.draw(in: badge)
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Cordelia: messages wait for you"
    return image
}

/// The mark with a sign at its lower right corner: a level, or a state that
/// passes (`SYMBOLS` in MenuTree.swift). The mark always stays. A sign drawn in
/// its place read as Cordelia gone from the bar (strategy #12, 18 December
/// 2026). A clear ring in the sign's own shape keeps the two apart.
///
/// A level's triangle is `large`: Russ asked for it twice the size ("the
/// triangle needs to be bigger, maybe 100% bigger"). That does not fit in the
/// mark's square, so the image widens: the mark at full size, and the triangle
/// as tall as the bar's icons, over the mark's lower right edge. A passing
/// state's sign stays small, inside the square, so the item does not change
/// width at every sync.
///
/// With a `colour` the sign is drawn in it, the mark in `markColour`, and the
/// image is not a template: that is red. Without one it is a template, and the
/// bar tints it.
func withSign(_ symbol: String, points: CGFloat = 18, colour: NSColor? = nil,
              markColour: NSColor = .black, large: Bool = false) -> NSImage {
    let side = large ? points : points * 0.52
    var config = NSImage.SymbolConfiguration(pointSize: side, weight: .bold)
    // A palette of one colour paints the "!" too, and it is lost: it is white on the sign.
    if let colour = colour { config = config.applying(.init(paletteColors: [.white, colour])) }
    let sign = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
    let width = large ? points + side * 0.78 : points
    let image = NSImage(size: NSSize(width: width, height: points), flipped: false) { rect in
        markColour.setStroke()
        let mark = large ? NSRect(x: 0, y: 0, width: points, height: points)
            : NSRect(x: 0, y: points * 0.2, width: points * 0.8, height: points * 0.8)
        strokeCordeliaMark(in: mark, weight: 2.75)
        guard let sign = sign else { return true }
        let at = fitted(sign.size, in: NSRect(x: rect.width - side, y: 0, width: side, height: side))
        // The ring: the sign erased a little way out in every direction, then drawn.
        let ring = points / 18 * 1.4
        for k in 0..<16 {
            let a = CGFloat(k) * .pi / 8
            sign.draw(in: at.offsetBy(dx: cos(a) * ring, dy: sin(a) * ring), from: .zero,
                      operation: .destinationOut, fraction: 1)
        }
        sign.draw(in: at)
        return true
    }
    image.isTemplate = colour == nil
    image.accessibilityDescription = "Cordelia"
    return image
}

/// `size` scaled to fit in `box`, centred, its shape kept: a symbol is rarely square.
private func fitted(_ size: NSSize, in box: NSRect) -> NSRect {
    guard size.width > 0, size.height > 0 else { return box }
    let scale = min(box.width / size.width, box.height / size.height)
    let w = size.width * scale, h = size.height * scale
    return NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
}

/// Writes the menu bar image as a PNG at `scale` times its size, black on
/// clear (a red sign in red), to look at it
/// (`Cordelia --make-menubar-image FILE [--bubble | --sign red|amber|syncing|offline]`).
func writeMenuBarImage(_ file: String, scale: Int = 8, bubble: Bool = false, sign: String? = nil) -> Bool {
    let points = CGFloat(18 * scale)
    let image: NSImage
    if let sign = sign, let symbol = SYMBOLS[sign] {
        image = withSign(symbol, points: points, colour: sign == "red" ? .systemRed : nil,
                         large: sign == "red" || sign == "amber")
    } else if bubble {
        image = withBubble(cordeliaMarkImage(points: points))
    } else {
        image = cordeliaMarkImage(points: points)
    }
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(image.size.width.rounded()),
                                     pixelsHigh: Int(points), bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: rep) else { return false }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    image.draw(in: NSRect(origin: .zero, size: image.size))
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else { return false }
    return FileManager.default.createFile(atPath: file, contents: png)
}
