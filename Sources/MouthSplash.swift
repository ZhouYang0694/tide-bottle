import CoreGraphics
import Foundation

struct MouthSplash {
    // A crest and its detached tip share a single trajectory through the instant of separation.
    private struct Crest {
        static let gravity = 655.0
        let origin: CGPoint
        let vx, up, depthDrift, radius, foot, pinch: Double
        let age, cutoff: TimeInterval
        let foreground: Bool

        var flight: Double { 2 * up / Self.gravity }
        func tip(at t: Double) -> CGPoint {
            CGPoint(x:origin.x + vx*t, y:origin.y + (depthDrift-up)*t + 0.5*Self.gravity*t*t)
        }
    }

    private struct Ripple {
        let center: CGPoint
        let age, extent, duration, strength: Double
    }

    private struct Entry {
        let center, side, span, age: Double
    }

    // A fixed seed per disturbance gives consecutive frames the same parcel of water.
    private struct Variation {
        var state: UInt64
        init(_ key: Int) { state = UInt64(truncatingIfNeeded:key) }
        mutating func unit() -> Double {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return Double((z ^ (z >> 31)) >> 11) / 9007199254740992.0
        }
        mutating func between(_ lo: Double, _ hi: Double) -> Double { lo + (hi-lo)*unit() }
    }

    private static let opening = BottleOverflow.opening
    private static let nearSurface: CGPath = {
        let p = CGMutablePath(), o = opening
        p.move(to:CGPoint(x:0,y:-78)); p.addLine(to:CGPoint(x:320,y:-78))
        p.addLine(to:CGPoint(x:320,y:o.midY)); p.addLine(to:CGPoint(x:o.maxX,y:o.midY))
        p.addQuadCurve(to:CGPoint(x:o.midX,y:o.maxY),control:CGPoint(x:o.maxX,y:o.maxY))
        p.addQuadCurve(to:CGPoint(x:o.minX,y:o.midY),control:CGPoint(x:o.minX,y:o.maxY))
        p.addLine(to:CGPoint(x:0,y:o.midY)); p.closeSubpath()
        return p
    }()
    private static let water = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,
        colors:[BottleArt.ink(0.16,0.47,0.50,0.92), BottleArt.ink(0.42,0.77,0.75,0.88),
                BottleArt.ink(0.80,0.96,0.91,0.90)] as CFArray,locations:[0,0.52,1])!
    private static let freeWater = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,
        colors:[BottleArt.ink(0.10,0.40,0.44,0.99),BottleArt.ink(0.25,0.65,0.67,0.90),
                BottleArt.ink(0.62,0.87,0.84,0.63),BottleArt.ink(0.86,0.98,0.93,0.96)]
            as CFArray,locations:[0,0.28,0.64,1])!
    private static let reflection = BottleArt.ink(0.96,1,0.96,0.90)
    private static let trough = BottleArt.ink(0.20,0.50,0.52,0.63)
    private static let lifetime = 1.35
    private var crests: [Crest] = []
    private var ripples: [Ripple] = []
    private var entries: [Entry] = []
    private let waterY: Double

    init?(now date: Date, overflow: TideOverflow?, retreat: TideRetreat?, pulse: TidePulse?, jumps: Bool,
          reduceMotion: Bool, fishSize: CGSize, waterY: Double, restY: Double, apexY: Double,
          entrySide: (TimeInterval) -> Double) {
        guard overflow != nil || (!reduceMotion && retreat != nil) else { return nil }
        self.waterY = waterY
        let now = reduceMotion ? (overflow?.began.addingTimeInterval(0.15) ?? date) : date
        let contactY = GlassArt.mouthY - fishSize.height * 0.44
        let descent = sqrt(max(0,min(1,(contactY-apexY)/(restY-apexY))))
        let flightToContact = TideOverflow.jumpDuration * (1+descent) / 2

        func collect(_ flow: TideOverflow, until end: Date?) {
            let age = now.timeIntervalSince(flow.began)
            let stop = end?.timeIntervalSince(flow.began) ?? .infinity
            guard age >= 0, age-stop < Self.lifetime else { return }
            func timeSinceImpact(_ time: Date) -> Double? {
                guard jumps && !reduceMotion else { return nil }
                return TideOverflow.jumpFraction(at:time.addingTimeInterval(-flightToContact),
                    pulse:pulse,overflow:flow,finishingJump:retreat?.finishingJump).map { $0*TideOverflow.jumpDuration }
            }
            // One small disturbance drifts around the mouth while it is full. Leave room for a fish impact.
            let interval = 1.48, cell = Int(floor(age/interval))
            for beat in max(0,cell-1)...cell {
                var v = Variation(beat &+ 37)
                let offset = v.between(0.04,0.74)
                let onset = Double(beat)*interval + (beat == 0 ? 0.02 : offset)
                let t = age-onset
                guard t >= 0, t < Self.lifetime, onset <= stop else { continue }
                if let nearby = timeSinceImpact(flow.began.addingTimeInterval(onset+0.20)), nearby < 0.84 { continue }
                let side = v.unit() < 0.5 ? -1.0 : 1.0
                let x = 160 + side*v.between(19,35)
                let depth = v.between(-0.92,0.92)
                let climb = v.between(128,156)
                let drift = side*v.between(-10,32)
                let diameter = v.between(0.13,0.16), foot = v.between(7,10)
                addCrest(x:x,depth:depth,vx:drift,up:climb,diameterOfMouth:diameter,foot:foot,pinch:v.between(0.060,0.088),
                         age:t,cutoff:stop-onset)
            }
            guard let t = timeSinceImpact(now), t < Self.lifetime else { return }
            let onset = age-t
            guard onset >= -0.0001, onset <= stop else { return }
            var v = Variation(Int((onset*100).rounded()) &+ 2153)
            let side = entrySide(t)
            let span = min(40,max(12,fishSize.width*0.45))
            let size = min(1,max(0.50,sqrt(fishSize.height/60)))
            let impactX = 160 + v.between(-2.6,2.6)
            if t < 0.43 { entries.append(Entry(center:impactX,side:side,span:span,age:t)) }
            addRipple(at:CGPoint(x:impactX,y:GlassArt.mouthY),age:t,extent:span*1.18,duration:0.73,strength:0.98)
            addRipple(at:CGPoint(x:impactX+side*2,y:GlassArt.mouthY),age:t-0.13,extent:span*0.79,duration:0.53,strength:0.43)

            // The leading shoulder throws a heavier tip; a few smaller parts shear off on different arcs.
            let root = impactX + side*span*v.between(0.42,0.56)
            let depth = v.between(0.22,0.88), climb = v.between(192,221)*size
            addCrest(x:root,depth:depth,vx:side*v.between(65,98),up:climb,diameterOfMouth:v.between(0.20,0.24),
                     foot:span*0.48,pinch:v.between(0.083,0.108),age:t,cutoff:stop-onset)
            let shear = v.between(0.019,0.052)
            addCrest(x:root+side*v.between(3,7),depth:depth-0.56,vx:side*v.between(74,108),
                     up:climb*v.between(0.56,0.77),diameterOfMouth:v.between(0.055,0.083),
                     foot:span*0.17,pinch:0.064,age:t-shear,cutoff:stop-onset-shear)
            let lag = v.between(0.044,0.088)
            addCrest(x:impactX-side*span*0.42,depth:-depth,vx:-side*v.between(36,73),
                     up:v.between(143,170)*size,diameterOfMouth:v.between(0.11,0.145),
                     foot:span*0.39,pinch:v.between(0.067,0.090),age:t-lag,cutoff:stop-onset-lag)
            if v.unit() < 0.57 {
                let late = v.between(0.075,0.112)
                addCrest(x:root-side*3,depth:0.12,vx:side*v.between(-12,19),
                         up:climb*v.between(0.72,1.03),diameterOfMouth:v.between(0.043,0.063),
                         foot:span*0.11,pinch:0.084,age:t-late,cutoff:stop-onset-late)
            }
        }
        if !reduceMotion, let retreat { collect(retreat.overflow,until:retreat.began) }
        if let overflow { collect(overflow,until:nil) }
    }

    private mutating func addCrest(x: Double, depth: Double, vx: Double, up: Double, diameterOfMouth: Double, foot: Double,
                                   pinch: Double, age: Double, cutoff: Double) {
        guard age >= 0, cutoff >= 0 else { return }
        let halfWidth = Self.opening.width/2-2, center = Self.opening.midX
        func surfaceY(_ point: Double) -> Double {
            let across = (point-center)/halfWidth
            return GlassArt.mouthY + depth*4*sqrt(max(0,1-across*across))
        }
        let y = surfaceY(x)
        let flight = 2*up/Crest.gravity
        // Choose the launch angle at the lip. The free tip subsequently follows gravity all the way back.
        let room = halfWidth - (vx >= 0 ? x-center : center-x)
        let landingX = x + room*tanh(vx*flight/room)
        // Both the illustrated opening and the drop pass through the bottle's one uniform display transform.
        let radius = Self.opening.width * diameterOfMouth / 2
        let crest = Crest(origin:CGPoint(x:x,y:y),vx:(landingX-x)/flight,up:up,depthDrift:(surfaceY(landingX)-y)/flight,radius:radius,
                          foot:foot,pinch:pinch,age:age,cutoff:cutoff,foreground:depth>=0)
        if age <= flight { crests.append(crest) }
        if cutoff >= pinch {
            addRipple(at:crest.tip(at:flight),age:age-flight,extent:radius*1.85,duration:0.25+radius*0.021,
                      strength:min(0.87,radius*0.09))
        }
    }

    private mutating func addRipple(at p: CGPoint, age: Double, extent: Double, duration: Double, strength: Double) {
        if age >= 0 && age < duration {
            ripples.append(Ripple(center:p,age:age,extent:extent,duration:duration,strength:strength))
        }
    }

    private static func ease(_ t: Double) -> Double {
        let f = max(0,min(1,t))
        return f*f*(3-2*f)
    }

    // A broad foot narrows into the moving tip, pinches away, then recoils into the surface.
    private func sheet(_ crest: Crest) -> CGPath? {
        let attached = min(crest.pinch,crest.cutoff)
        let t = min(crest.age,attached)
        let drain = 1-Self.ease((crest.age-attached)/0.132)
        guard t > 0, drain > 0.012 else { return nil }
        let o = crest.origin, p = crest.tip(at:t)
        let lift = (o.y-p.y)*drain
        let head = CGPoint(x:o.x+(p.x-o.x)*drain,y:o.y-lift)
        let dir = crest.vx >= 0 ? 1.0 : -1.0
        let w = crest.foot*Self.ease(t/0.044)*sqrt(drain)
        let neck = min(crest.radius,crest.foot*0.43)*(1-0.90*Self.ease(t/crest.pinch))*drain
        let base = o.y+0.5
        let path = CGMutablePath()
        path.move(to:CGPoint(x:o.x-dir*w,y:base))
        path.addCurve(to:CGPoint(x:head.x-dir*neck,y:head.y),
            control1:CGPoint(x:o.x+dir*w*0.13,y:base-0.35),
            control2:CGPoint(x:head.x-dir*(neck+0.18*w),y:head.y+0.60*lift))
        path.addQuadCurve(to:CGPoint(x:head.x+dir*neck,y:head.y+0.45),
                          control:CGPoint(x:head.x,y:head.y-0.8*neck))
        path.addCurve(to:CGPoint(x:o.x+dir*w,y:base),
            control1:CGPoint(x:head.x+dir*(neck+0.09*w),y:head.y+lift*0.64),
            control2:CGPoint(x:o.x+dir*(0.72*w),y:base-0.16*lift))
        path.addQuadCurve(to:CGPoint(x:o.x-dir*w,y:base),control:CGPoint(x:o.x,y:base+0.9))
        path.closeSubpath()
        return path
    }

    private func drawCrest(_ crest: Crest, in c: CGContext) {
        let root = sheet(crest)
        let head = crest.tip(at:crest.age)
        let o = crest.origin
        var capPath: CGPath?
        var capRadius = 0.0
        if crest.age <= crest.cutoff || crest.cutoff >= crest.pinch {
            // At the pinch the bulb still has a tail. Surface tension rounds it out before the apex.
            let t = crest.age, free = max(0,t-crest.pinch)
            let vy = Crest.gravity*t-crest.up+crest.depthDrift
            let tail = exp(-free/0.059)
            let oscillation = (1-exp(-free/0.021))*exp(-free/0.095)*sin(73*free)
            let stretch = 1 + 0.45*tail + 0.15*oscillation + 0.13*max(0,vy/crest.up)
            let submerge = Self.ease((crest.flight-t)/0.034)
            let r = crest.radius*Self.ease(t/0.058)*sqrt(submerge)
            if r > 0.04 {
                let exposure = min(1.3,hypot(crest.vx,vy)*0.006)*Self.ease(free/0.045)
                let a = r*stretch + exposure, b = r/stretch
                let cap = CGMutablePath()
                cap.move(to:CGPoint(x:a,y:0))
                cap.addCurve(to:CGPoint(x:0,y:b),control1:CGPoint(x:a,y:0.62*b),control2:CGPoint(x:0.56*a,y:b))
                cap.addCurve(to:CGPoint(x:-a*(1+0.87*tail),y:0),control1:CGPoint(x:-a*0.67,y:b),control2:CGPoint(x:-a*(0.73+tail),y:b*0.28))
                cap.addCurve(to:CGPoint(x:0,y:-b),control1:CGPoint(x:-a*(0.8+0.39*tail),y:-b*0.55),control2:CGPoint(x:-a*0.55,y:-b))
                cap.addCurve(to:CGPoint(x:a,y:0),control1:CGPoint(x:a*0.55,y:-b),control2:CGPoint(x:a,y:-b*0.61))
                cap.closeSubpath()
                let orientation = atan2(vy,crest.vx)
                let pose = CGAffineTransform(translationX:head.x,y:head.y).rotated(by:orientation)
                    .scaledBy(x:1,y:crest.vx < 0 ? -1 : 1)
                var transform = pose
                capPath = cap.copy(using:&transform)
                capRadius = r
            }
        }
        let freeLook = Self.ease((crest.age-crest.pinch)/0.066)
        let p = crest.tip(at:min(crest.age,crest.pinch,crest.cutoff))
        if let root {
            let joined = CGMutablePath()
            joined.addPath(root)
            if let capPath, freeLook < 1 { joined.addPath(capPath) }
            let top = CGPoint(x:p.x-1,y:p.y-1)
            if freeLook < 1 { fill(joined,in:c,with:Self.water,from:o,to:top,alpha:1-freeLook) }
            if freeLook > 0 { fill(root,in:c,with:Self.water,from:o,to:top,alpha:freeLook) }
            c.saveGState()
            c.addPath(root); c.clip()
            c.setAlpha(0.70*(1-Self.ease((crest.age-crest.pinch)/0.10)))
            c.setStrokeColor(Self.reflection); c.setLineWidth(1.05)
            c.move(to:CGPoint(x:o.x-crest.foot*0.65,y:o.y))
            c.addQuadCurve(to:CGPoint(x:p.x-0.7,y:p.y+1.5),control:CGPoint(x:o.x+0.4,y:o.y-0.35))
            c.strokePath(); c.restoreGState()
        }
        guard let capPath, freeLook > 0 else { return }
        let r = capRadius
        let shade = r > 1.5 ? Self.freeWater : Self.water
        fill(capPath,in:c,with:shade,from:CGPoint(x:head.x+r*0.50,y:head.y+r),
             to:CGPoint(x:head.x-r*0.49,y:head.y-r),alpha:freeLook)
        guard r > 1.5 else { return }
        c.saveGState()
        c.addPath(capPath); c.clip()
        c.setAlpha(freeLook); c.setLineWidth(r*0.17); c.setStrokeColor(Self.reflection)
        c.move(to:CGPoint(x:head.x-r*0.79,y:head.y-r*0.06))
        c.addQuadCurve(to:CGPoint(x:head.x-r*0.05,y:head.y-r*0.67),
                       control:CGPoint(x:head.x-r*0.64,y:head.y-r*0.58))
        c.strokePath()
        c.restoreGState()
    }

    private func fill(_ path: CGPath, in c: CGContext, with gradient: CGGradient,
                      from start: CGPoint, to end: CGPoint, alpha: Double) {
        c.saveGState()
        c.setAlpha(alpha); c.addPath(path); c.clip()
        c.drawLinearGradient(gradient,start:start,end:end,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
    }

    private func drawRipples(in c: CGContext, foreground: Bool) {
        let surface = 1-Self.ease((waterY-GlassArt.mouthY)/8)
        guard !ripples.isEmpty, surface > 0 else { return }
        c.saveGState()
        c.addEllipse(in:Self.opening); c.clip()
        for wave in ripples {
            let t = wave.age/wave.duration
            let r = 1+wave.extent*(1-pow(1-t,1.7))
            let opacity = wave.strength*surface*Self.ease(t/0.10)*pow(1-t,1.35)
            let cy = wave.center.y + min(5,max(0,waterY-GlassArt.mouthY))
            let arc = CGMutablePath()
            // Perspective flattens the travelling crest into broken arcs of reflected light.
            let angles = foreground ? (0.21,2.60) : (3.31,5.65)
            for i in 0...14 {
                let a = angles.0+(angles.1-angles.0)*Double(i)/14
                let p = CGPoint(x:wave.center.x+r*cos(a),y:cy+0.105*r*sin(a))
                if i == 0 { arc.move(to:p) } else { arc.addLine(to:p) }
            }
            c.setAlpha(opacity)
            c.setLineWidth(1.55); c.setStrokeColor(Self.trough); c.addPath(arc); c.strokePath()
            c.saveGState()
            c.translateBy(x:0,y:-0.58)
            c.setLineWidth(0.86); c.setStrokeColor(Self.reflection); c.addPath(arc); c.strokePath()
            c.restoreGState()
        }
        c.restoreGState()
    }

    // The belly displaces a widening film of water. Its leading edge folds over on the side of the impulse.
    private func drawEntry(_ entry: Entry, in c: CGContext) {
        let t = entry.age, fade = 1-Self.ease((t-0.30)/0.13)
        let wet = fade * (1-Self.ease((waterY-GlassArt.mouthY)/8))
        guard t > 0, wet > 0 else { return }
        let width = entry.span*(1-exp(-t/0.081))
        let lift = entry.span*0.39*(1-exp(-t/0.040))*exp(-max(0,t-0.092)/0.112)*wet
        let y = Self.opening.midY+1.5
        func point(_ x: Double, _ h: Double) -> CGPoint {
            CGPoint(x:entry.center+entry.side*width*x,y:y+1.6*max(0,1-x*x)-h*lift)
        }
        let lip = CGMutablePath()
        lip.move(to:point(-0.95,0.02))
        lip.addCurve(to:point(-0.62,0.29),control1:point(-0.80,0.06),control2:point(-0.74,0.36))
        lip.addCurve(to:point(-0.04,-0.025),control1:point(-0.46,0.23),control2:point(-0.36,-0.035))
        lip.addCurve(to:point(0.61,0.38),control1:point(0.22,-0.025),control2:point(0.45,0.08))
        lip.addCurve(to:point(1.06,1.0),control1:point(0.78,0.69),control2:point(0.94,1.04))
        let film = lip.mutableCopy()!
        film.addCurve(to:point(0.98,0.10),control1:point(1.15,1.02),control2:point(1.02,0.28))
        film.addQuadCurve(to:point(-0.95,0.02),control:CGPoint(x:entry.center,y:y+6.4))
        film.closeSubpath()
        c.saveGState()
        c.setAlpha(wet*Self.ease(t/0.055))
        c.saveGState()
        c.addPath(film); c.clip()
        c.drawLinearGradient(Self.water,start:point(0.2,-0.2),end:point(0.36,0.94),
                             options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
        c.setStrokeColor(Self.reflection); c.setLineWidth(1.20); c.addPath(lip); c.strokePath()
        c.restoreGState()
    }

    func draw(in c: CGContext, foreground: Bool) {
        c.saveGState()
        defer { c.restoreGState() }
        if foreground {
            c.addPath(Self.nearSurface); c.clip()
            for entry in entries { drawEntry(entry,in:c) }
        }
        drawRipples(in:c,foreground:foreground)
        for crest in crests where crest.foreground == foreground { drawCrest(crest,in:c) }
    }
}
