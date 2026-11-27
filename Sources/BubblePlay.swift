import CoreGraphics
import Foundation

// Each pass ends where the next mirrored pass begins. The bubble pops at the fish's nose.
struct BubblePlay {
    let fish: CGPoint
    let tilt: Double
    let turn: FishTurn
    let bubble: CGPoint
    let radius: Double
    let burst: Double
    private let side: Double

    init(seconds: Double, level: Double, fishSize: CGSize, reduceMotion: Bool) {
        let cycles = reduceMotion ? 0.43 : max(0,seconds) / 6.8
        let t = cycles - floor(cycles)
        side = Int(floor(cycles)).isMultiple(of:2) ? 1 : -1
        let depth = 283 - level
        let baseY = level + depth * 0.57
        // Leave room above the dorsal fin when the fish rises to touch a bubble at low tide.
        let headroom = max(0, baseY - level - fishSize.height / 2 - 6)
        let lift = min(21, depth * 0.19, headroom)
        func ease(_ value: Double) -> Double {
            let v = min(1,max(0,value))
            return v * v * (3 - 2 * v)
        }
        let approach = ease((t - 0.16) / 0.46)
        let recoil = sin(.pi * ease((t - 0.62) / 0.24))
        let dive = ease((t - 0.62) / 0.36)
        let rounding = FishTurn.eased((t-0.70)/0.30)
        turn = FishTurn(progress:rounding,startsMirrored:side > 0)
        let arc = sin(.pi*rounding)
        fish = CGPoint(x:160 + side * (-20 + 40*approach - 9*recoil + 3.6*arc),
                       y:baseY - lift*(approach-dive) + 3*recoil - min(5,headroom*0.45)*arc)
        tilt = side*(-0.13*sin(.pi*approach) + 0.17*recoil - 0.11*sin(2 * .pi*rounding))
        let rise = ease(t / 0.61)
        bubble = CGPoint(x:160 + side * (20 + fishSize.width * 0.40 + (1 - rise) * 3 * sin(2 * .pi * t)),
                         y:baseY - lift - 4 + (1 - rise) * min(27,depth * 0.27))
        radius = 8.5 * ease(t / 0.20)
        burst = (t - 0.62) / 0.27
    }

    func draw(in c: CGContext) {
        guard radius > 0.1, burst < 1 else { return }
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x:bubble.x,y:bubble.y)
        if burst < 0 {
            let rect = CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)
            c.setFillColor(CGColor(srgbRed:0.78,green:0.96,blue:1,alpha:0.65))
            c.setStrokeColor(CGColor(srgbRed:0.29,green:0.58,blue:0.62,alpha:0.92))
            c.setLineWidth(1.45)
            c.addEllipse(in:rect); c.drawPath(using:.fillStroke)
            c.setStrokeColor(CGColor(gray:1,alpha:0.96)); c.setLineWidth(1.7)
            c.addArc(center:.zero,radius:radius*0.64,startAngle:3.58,endAngle:4.77,clockwise:false)
            c.strokePath()
            return
        }
        let spread = sin(.pi * burst / 2), ring = radius + 8 * spread
        c.setAlpha(1 - burst)
        c.setStrokeColor(CGColor(gray:1,alpha:0.85)); c.setLineWidth(1.3)
        c.strokeEllipse(in:CGRect(x:-ring,y:-ring,width:2*ring,height:2*ring))
        for i in 0..<5 {
            let angle = Double(i) * 2 * .pi / 5 - 1.19
            let reach = (i.isMultiple(of:2) ? 26.0 : 19.0) * spread + 5
            let x = side * cos(angle) * reach, y = sin(angle) * reach - 5 * spread
            let size = (i.isMultiple(of:2) ? 4.7 : 3.1) * (1 - burst * 0.5)
            c.setFillColor(i.isMultiple(of:2) ? CGColor(srgbRed:1,green:0.82,blue:0.41,alpha:1) : CGColor(gray:1,alpha:1))
            c.setStrokeColor(CGColor(srgbRed:0.28,green:0.47,blue:0.43,alpha:0.60)); c.setLineWidth(0.8)
            for j in 0..<8 {
                let a = Double(j) * .pi / 4
                let r = j.isMultiple(of:2) ? size : size * 0.32
                let p = CGPoint(x:x + cos(a)*r,y:y + sin(a)*r)
                if j == 0 { c.move(to:p) } else { c.addLine(to:p) }
            }
            c.closePath(); c.drawPath(using:.fillStroke)
        }
    }
}
