import CoreGraphics
import Foundation

enum BottleOverflow {
    static let opening = CGRect(x:113,y:24.3,width:94,height:10.6)
    private static let water = BottleArt.ink(0.47,0.85,0.79)
    private static let sheen = BottleArt.ink(0.94,1,0.94,0.94)

    static func drawMouth(in c: CGContext, level: Double, phase: Double) {
        let fill = min(1,(43 - level) / (43 - GlassArt.mouthY))
        guard fill > 0 else { return }
        let y = opening.maxY - (opening.height + 1) * fill
        c.saveGState()
        defer { c.restoreGState() }
        c.addEllipse(in:opening)
        c.clip()
        let surface = CGMutablePath()
        surface.move(to:CGPoint(x:110,y:y + 0.5))
        surface.addQuadCurve(to:CGPoint(x:210,y:y),control:CGPoint(x:158,y:y - 1.4 + sin(phase)*0.6))
        surface.addLine(to:CGPoint(x:210,y:37))
        surface.addLine(to:CGPoint(x:110,y:37))
        surface.closeSubpath()
        c.addPath(surface)
        c.setFillColor(water)
        c.fillPath()
        c.setStrokeColor(sheen)
        c.setLineWidth(1.2)
        c.move(to:CGPoint(x:128,y:max(28,y + 1.2)))
        c.addQuadCurve(to:CGPoint(x:151,y:max(26.6,y + 0.7)),control:CGPoint(x:139,y:max(26.5,y + 0.1)))
        c.strokePath()
    }
}
