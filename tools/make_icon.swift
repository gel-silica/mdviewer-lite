import AppKit

// Generates a soft, Apple-flavoured app icon: a blue squircle with a white
// Markdown mark (rounded-rect border + "M" + down arrow). Usage:
//   swift tools/make_icon.swift <output.iconset dir>

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.iconset"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let D: CGFloat = 256                                  // design canvas (square)
let artScale: CGFloat = 0.75                          // 208x128 art -> design
let ox: CGFloat = 50, oy: CGFloat = 80               // art offset within canvas

// map a point from 208x128 art space into AppKit (bottom-left origin) design space
func ak(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
    NSPoint(x: ox + x * artScale, y: D - (oy + y * artScale))
}
func poly(_ pts: [(CGFloat, CGFloat)]) -> NSBezierPath {
    let p = NSBezierPath()
    for (i, pt) in pts.enumerated() {
        let q = ak(pt.0, pt.1)
        if i == 0 { p.move(to: q) } else { p.line(to: q) }
    }
    p.close()
    return p
}

func drawArt() {
    // squircle background with a soft vertical blue gradient
    let squircle = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: D, height: D),
                                xRadius: D * 0.225, yRadius: D * 0.225)
    let top    = NSColor(srgbRed: 0.36, green: 0.66, blue: 1.00, alpha: 1)
    let bottom = NSColor(srgbRed: 0.04, green: 0.49, blue: 1.00, alpha: 1)
    NSGradient(starting: top, ending: bottom)!.draw(in: squircle, angle: -90)

    // gentle top sheen
    let sheen = NSBezierPath(roundedRect: NSRect(x: 0, y: D * 0.52, width: D, height: D * 0.48),
                             xRadius: D * 0.225, yRadius: D * 0.225)
    NSColor(white: 1, alpha: 0.06).setFill()
    sheen.fill()

    NSColor.white.setFill()
    NSColor.white.setStroke()

    // rounded-rect border of the mark (art rect x6,y6,w196,h116 -> design)
    let bx = ox + 6 * artScale
    let bw = 196 * artScale
    let bh = 116 * artScale
    let by = D - (oy + 6 * artScale + bh)
    let border = NSBezierPath(roundedRect: NSRect(x: bx, y: by, width: bw, height: bh),
                              xRadius: 18 * artScale, yRadius: 18 * artScale)
    border.lineWidth = 12 * artScale
    border.stroke()

    // the "M"
    poly([(36,92),(36,36),(54,36),(74,62),(94,36),(112,36),(112,92),
          (96,92),(96,60),(74,86),(52,60),(52,92)]).fill()

    // the down arrow
    poly([(138,36),(160,36),(160,66),(180,66),(150,98),(120,66),(138,66)]).fill()
}

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                              isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: px, height: px)
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    ctx.imageInterpolation = .high
    NSGraphicsContext.current = ctx
    let xf = NSAffineTransform()
    xf.scale(by: CGFloat(px) / D)
    xf.concat()
    drawArt()
    ctx.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let targets: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png"),
]
for (px, name) in targets {
    try! render(px).write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
}
print("icon: wrote \(targets.count) png(s) to \(outDir)")
