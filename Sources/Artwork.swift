import AppKit
import CoreGraphics

enum BottleArt {
    static let size = CGSize(width: 164, height: 166)
    static func markY(_ height: Double) -> CGFloat { 135 - height * 29 }
    static func ink(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    private static func body() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 55, y: 27))
        p.addLine(to: CGPoint(x: 55, y: 36))
        p.addCurve(to: CGPoint(x: 30, y: 65), control1: CGPoint(x: 55, y: 46), control2: CGPoint(x: 31, y: 45))
        p.addCurve(to: CGPoint(x: 29, y: 126), control1: CGPoint(x: 26, y: 84), control2: CGPoint(x: 28, y: 111))
        p.addQuadCurve(to: CGPoint(x: 47, y: 148), control: CGPoint(x: 30, y: 146))
        p.addQuadCurve(to: CGPoint(x: 101, y: 148), control: CGPoint(x: 75, y: 152))
        p.addQuadCurve(to: CGPoint(x: 118, y: 126), control: CGPoint(x: 117, y: 145))
        p.addCurve(to: CGPoint(x: 117, y: 65), control1: CGPoint(x: 120, y: 99), control2: CGPoint(x: 119, y: 75))
        p.addCurve(to: CGPoint(x: 92, y: 36), control1: CGPoint(x: 115, y: 46), control2: CGPoint(x: 92, y: 46))
        p.addLine(to: CGPoint(x: 92, y: 27)); p.closeSubpath()
        return p
    }

    private static func wave(at y: CGFloat, phase: Double, amplitude: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for x in stride(from: 22, through: 126, by: 2) {
            let h = y + amplitude * sin(Double(x) / 18 + phase) + 0.45 * sin(Double(x) / 9 - phase)
            let point = CGPoint(x: CGFloat(x), y: h)
            if x == 22 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.addLine(to: CGPoint(x: 126, y: 155)); p.addLine(to: CGPoint(x: 22, y: 155)); p.closeSubpath()
        return p
    }

    static func bottle(_ c: CGContext, height input: Double, phase: Double, dark: Bool,
                       pulseMark: Int? = nil, strength: Double = 0) {
        let height = min(3, max(0, input)), y = markY(height)
        let outline = dark ? ink(0.62, 0.88, 0.83) : ink(0.12, 0.31, 0.30)
        c.saveGState()
        defer { c.restoreGState() }
        c.setLineCap(.round); c.setLineJoin(.round)
        c.setFillColor(dark ? ink(0.05, 0.12, 0.12, 0.40) : ink(0.22, 0.38, 0.34, 0.12))
        c.fillEllipse(in: CGRect(x: 24, y: 147, width: 101, height: 9))
        let glass = body()
        c.addPath(glass)
        c.setFillColor(dark ? ink(0.20, 0.35, 0.34) : ink(0.83, 0.92, 0.86)); c.fillPath()
        c.saveGState()
        c.addPath(glass); c.clip()
        c.addPath(wave(at: y - 2, phase: -phase + 1.7, amplitude: 1.8))
        c.setFillColor(dark ? ink(0.49, 0.83, 0.73) : ink(0.42, 0.74, 0.65)); c.fillPath()
        c.saveGState()
        c.addPath(wave(at: y, phase: phase, amplitude: 1.65)); c.clip()
        let sea = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                             colors: [ink(0.27, 0.66, 0.61), ink(0.08, 0.40, 0.40)] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(sea, start: CGPoint(x: 47, y: y - 2), end: CGPoint(x: 98, y: 151), options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
        c.restoreGState()
        c.setStrokeColor(ink(0.92, 1, 0.96, 0.76)); c.setLineWidth(1.1)
        if height > 0.36 {
            for (x, shift, rad) in [(50.0, 0.3, 2.2), (55.0, 2.0, 1.3), (94.0, 1.1, 1.8)] {
                let cy = min(135, y + 10 + shift * 4 + 2.5 * sin(phase * 0.65 + shift))
                c.strokeEllipse(in: CGRect(x: x, y: cy, width: rad * 2, height: rad * 2))
            }
        }
        c.setStrokeColor(ink(1, 1, 0.97, dark ? 0.40 : 0.70)); c.setLineWidth(3.2)
        c.move(to: CGPoint(x: 37, y: 87)); c.addQuadCurve(to: CGPoint(x: 45, y: 53), control: CGPoint(x: 36, y: 59)); c.strokePath()
        c.setLineWidth(1.8); c.move(to: CGPoint(x: 36, y: 95)); c.addLine(to: CGPoint(x: 36, y: 105)); c.strokePath()
        c.restoreGState()
        c.addPath(glass); c.setStrokeColor(outline); c.setLineWidth(2.1); c.strokePath()
        let lip = CGPath(roundedRect: CGRect(x: 52, y: 21, width: 43, height: 8), cornerWidth: 3.7, cornerHeight: 3.7, transform: nil)
        c.addPath(lip); c.setFillColor(dark ? ink(0.23, 0.37, 0.35) : ink(0.84, 0.92, 0.84)); c.setStrokeColor(outline)
        c.setLineWidth(1.9); c.drawPath(using: .fillStroke)

        // At the upper mark a small fish peeks over the mouth of the bottle.
        if height >= 2.97 {
            let appear = min(1, max(0, (height - 2.97) / 0.03))
            c.saveGState()
            c.clip(to: CGRect(x: 51, y: 0, width: 47, height: 22))
            c.translateBy(x: 0, y: (1 - appear) * 10 + sin(phase) * 0.8)
            let fish = ink(0.87, 0.45, 0.26)
            c.setFillColor(fish)
            c.move(to: CGPoint(x: 65, y: 19)); c.addLine(to: CGPoint(x: 57, y: 14)); c.addLine(to: CGPoint(x: 58, y: 23)); c.closePath(); c.fillPath()
            c.fillEllipse(in: CGRect(x: 63, y: 12, width: 22, height: 14))
            c.setFillColor(ink(0.14, 0.22, 0.20)); c.fillEllipse(in: CGRect(x: 77.5, y: 15.3, width: 2.6, height: 2.7))
            c.restoreGState()
        }
        for n in 0...3 {
            let yy = markY(Double(n))
            let flash = pulseMark == n ? strength : 0
            if flash > 0.01 {
                c.setFillColor(ink(0.94, 0.60, 0.30, CGFloat(0.32 * flash)))
                let glow = CGRect(x: 97, y: yy - 5, width: 31, height: 10)
                c.addPath(CGPath(roundedRect: glow, cornerWidth: 5, cornerHeight: 5, transform: nil)); c.fillPath()
            }
            c.setStrokeColor(flash > 0.22 ? (dark ? ink(1, 0.77, 0.46) : ink(0.65, 0.28, 0.11)) : outline)
            c.setLineWidth(1.3 + 1.7 * flash)
            c.move(to: CGPoint(x: 101 - 3 * flash, y: yy)); c.addLine(to: CGPoint(x: 122, y: yy)); c.strokePath()
        }
    }

    static func statusImage(height: Double, pulse: TidePulse?, brightness: Double) -> NSImage {
        let img = NSImage(size: NSSize(width: 23, height: 20), flipped: true) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            defer { c.restoreGState() }
            let black = CGColor(gray: 0, alpha: 1)
            c.setLineJoin(.round); c.setLineCap(.round)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 8.1, y: 3.4)); p.addLine(to: CGPoint(x: 8.1, y: 5))
            p.addQuadCurve(to: CGPoint(x: 4.2, y: 8.2), control: CGPoint(x: 4.1, y: 6.4))
            p.addLine(to: CGPoint(x: 4.2, y: 15.6)); p.addQuadCurve(to: CGPoint(x: 6.8, y: 18), control: CGPoint(x: 4.2, y: 18))
            p.addLine(to: CGPoint(x: 13.5, y: 18)); p.addQuadCurve(to: CGPoint(x: 16.1, y: 15.6), control: CGPoint(x: 16.1, y: 18))
            p.addLine(to: CGPoint(x: 16.1, y: 8.2)); p.addQuadCurve(to: CGPoint(x: 12.2, y: 5), control: CGPoint(x: 16.1, y: 6.4))
            p.addLine(to: CGPoint(x: 12.2, y: 3.4)); p.closeSubpath()
            c.addPath(p); c.setStrokeColor(black); c.setLineWidth(1.25); c.strokePath()
            c.setStrokeColor(black); c.setLineWidth(1.2)
            c.move(to: CGPoint(x: 7.2, y: 3.4)); c.addLine(to: CGPoint(x: 13.1, y: 3.4)); c.strokePath()
            let yy = 16.4 - 3.15 * max(0, min(WaterMeter.brimHeight, height))
            c.saveGState(); c.addPath(p); c.clip(); c.setFillColor(black)
            c.move(to: CGPoint(x: 4, y: yy)); c.addQuadCurve(to: CGPoint(x: 16.3, y: yy - 0.1), control: CGPoint(x: 10, y: yy - 1.3))
            c.addLine(to: CGPoint(x: 17, y: 19)); c.addLine(to: CGPoint(x: 4, y: 19)); c.closePath(); c.fillPath(); c.restoreGState()
            for n in 0...3 {
                let y = 16.4 - Double(n) * 3.15
                let emphasis = pulse?.crossing.mark == n ? brightness : 0
                c.setLineWidth(0.95 + emphasis * 1.25); c.move(to: CGPoint(x: 18, y: y)); c.addLine(to: CGPoint(x: 19.5 + emphasis * 2, y: y)); c.strokePath()
            }
            if height >= 2.9999 {
                c.setFillColor(black); c.fillEllipse(in: CGRect(x: 9.0, y: 0.5, width: 4.5, height: 2.6))
                c.move(to: CGPoint(x: 10, y: 2.2)); c.addLine(to: CGPoint(x: 6.6, y: 0.5)); c.addLine(to: CGPoint(x: 7, y: 2.8)); c.closePath(); c.fillPath()
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}
