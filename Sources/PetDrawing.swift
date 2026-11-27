import AppKit

@MainActor
enum PetDrawing {
    // Artwork is drawn in the original 320-unit design space. Headroom belongs to the jump.
    static let viewport = CGRect(x:30, y:-78, width:260, height:382)
    static let bottleHeight = 282.0
    static let phaseRate = 1.35
    static let frameInterval = 1.0/30.0
    private static let swimRate = 0.58
    private static let jumpApexY = -33.0
    private static let brimSwimDepth = 52.0
    private static let sheet = CGRect(x:0, y:0, width:320, height:328)
    private static let lip = CGPath(roundedRect:CGRect(x:101,y:19,width:118,height:30),cornerWidth:12,cornerHeight:10,transform:nil)
    private static let colorSpace = CGColorSpace(name:CGColorSpace.sRGB)!
    private static func color(_ r: CGFloat,_ g: CGFloat,_ b: CGFloat,_ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed:r,green:g,blue:b,alpha:a)
    }
    private static let water = CGGradient(colorsSpace:colorSpace,colors:[
        color(0.52,0.86,0.79,0.93), color(0.38,0.73,0.70,0.94)
    ] as CFArray,locations:[0,1])!
    private static let rearWater = color(0.70,0.91,0.84,0.83)
    private static let waveEdge = color(0.22,0.52,0.50,0.70)
    private static let waveHighlight = color(1,1,0.93,0.89)
    private static let tickRim = color(0.945,0.984,0.910,0.70)
    private static let tickInk = color(0.243,0.427,0.408)

    static func transform(in size: CGSize) -> CGAffineTransform {
        let scale = min(size.width/viewport.width,size.height/viewport.height)
        return CGAffineTransform(a:scale,b:0,c:0,d:scale,
            tx:(size.width-viewport.width*scale)/2-viewport.minX*scale,
            ty:(size.height-viewport.height*scale)/2-viewport.minY*scale)
    }
    static func contains(_ local: CGPoint, size: CGSize, glass: GlassArt) -> Bool {
        let point = local.applying(transform(in:size).inverted())
        return glass.outline.contains(point) || lip.contains(point)
    }

    static func animatedBounds(in size: CGSize, glass: GlassArt, state: TideFrame, playing: Bool) -> CGRect {
        let bounds = CGRect(origin:.zero,size:size)
        // A jump, splash or flashing mark can reach above the waterline.
        guard state.pulse == nil, state.overflow == nil, state.retreat == nil else { return bounds }
        let top = glass.surface(at:state.height) - (playing ? 32 : 12)
        let water = CGRect(x:viewport.minX,y:top,width:viewport.width,height:viewport.maxY-top)
        return water.applying(transform(in:size)).insetBy(dx:-1,dy:-1).integral.intersection(bounds)
    }
    private static func image(_ image: CGImage, in rect: CGRect, on c: CGContext) {
        c.saveGState()
        c.translateBy(x:rect.minX,y:rect.maxY)
        c.scaleBy(x:1,y:-1)
        c.draw(image,in:CGRect(origin:.zero,size:rect.size))
        c.restoreGState()
    }

    private struct WaterBase {
        let level, cut: CGFloat
        let image: CGImage
    }
    private final class WaterCache {
        var previousLevel: CGFloat?
        var base: WaterBase?
    }
    private struct GlassLayers {
        let sourceBack, sourceFront: CGImage
        let rect: CGRect
        let size: CGSize
        let back, front: CGImage
        let water = WaterCache()
    }

    private static func rasterContext(rect: CGRect, pixels: CGSize) -> CGContext? {
        guard let bitmap = CGContext(data:nil,width:Int(pixels.width),height:Int(pixels.height),
                                     bitsPerComponent:8,bytesPerRow:0,space:colorSpace,bitmapInfo:FishPoseSheet.format.rawValue) else { return nil }
        bitmap.translateBy(x:0,y:pixels.height)
        bitmap.scaleBy(x:pixels.width/rect.width,y:-pixels.height/rect.height)
        bitmap.translateBy(x:-rect.minX,y:-rect.minY)
        bitmap.interpolationQuality = .medium
        return bitmap
    }

    // The desktop and settings preview can have different pixel grids. Keep both,
    // and rebuild from the original glass when the skin or backing scale changes.
    private static var glassCache: [GlassLayers] = []
    private static func layers(for glass: GlassArt, in c: CGContext) -> GlassLayers? {
        let transform = c.ctm
        guard transform.b == 0, transform.c == 0, transform.a != 0, transform.d != 0 else { return nil }
        let pixels = c.convertToDeviceSpace(viewport.intersection(sheet)).standardized.integral
        guard pixels.width >= 1, pixels.height >= 1,
              pixels.width <= CGFloat(glass.back.width), pixels.height <= CGFloat(glass.back.height) else { return nil }
        let rect = c.convertToUserSpace(pixels).standardized
        if let hit = glassCache.first(where: {
            $0.sourceBack === glass.back && $0.sourceFront === glass.front && $0.size == pixels.size &&
            abs($0.rect.minX - rect.minX) < 0.00001 && abs($0.rect.minY - rect.minY) < 0.00001 &&
            abs($0.rect.width - rect.width) < 0.00001 && abs($0.rect.height - rect.height) < 0.00001
        }) { return hit }
        func raster(_ source: CGImage, withMarks: Bool) -> CGImage? {
            guard let bitmap = rasterContext(rect:rect,pixels:pixels.size) else { return nil }
            image(source,in:sheet,on:bitmap)
            if withMarks {
                bitmap.setLineCap(.round)
                drawMarks(in:bitmap,glass:glass)
            }
            return bitmap.makeImage()
        }
        guard let back = raster(glass.back,withMarks:false), let front = raster(glass.front,withMarks:true) else { return nil }
        let layers = GlassLayers(sourceBack:glass.back,sourceFront:glass.front,rect:rect,size:pixels.size,back:back,front:front)
        if glassCache.count == 2 { glassCache.removeFirst() }
        glassCache.append(layers)
        return layers
    }
    // Two equal levels mean the water has settled. Cache only the part below
    // every wave crest, splitting at a physical pixel boundary.
    private static func settledBack(_ layers: GlassLayers, glass: GlassArt, level: CGFloat) -> WaterBase? {
        let previous = layers.water.previousLevel
        layers.water.previousLevel = level
        if let base = layers.water.base, base.level == level { return base }
        guard previous == level, let bitmap = rasterContext(rect:layers.rect,pixels:layers.size) else { return nil }
        let scale = layers.size.height/layers.rect.height
        let cut = layers.rect.minY + ceil((level+8-layers.rect.minY)*scale)/scale
        image(layers.back,in:layers.rect,on:bitmap)
        let deep = CGRect(x:0,y:cut,width:sheet.width,height:312-cut)
        bitmap.clip(to:deep)
        bitmap.addPath(glass.waterCavity); bitmap.clip()
        bitmap.setFillColor(rearWater); bitmap.fill(deep)
        fillWater(bitmap,level:level)
        guard let image = bitmap.makeImage() else { return nil }
        let base = WaterBase(level:level,cut:cut,image:image)
        layers.water.base = base
        return base
    }
    private static func waveY(_ x: Double, _ level: Double, _ phase: Double) -> Double {
        level + sin(x*0.038 + phase)*1.70 + sin(x*0.067 - phase*0.63)*0.68
    }
    private static func wave(level: Double, phase: Double, closed: Bool) -> CGPath {
        let path = CGMutablePath()
        path.move(to:CGPoint(x:0,y:waveY(0,level,phase)))
        for x in stride(from:4.0,through:320.0,by:4) {
            path.addLine(to:CGPoint(x:x,y:waveY(x,level,phase)))
        }
        if closed {
            path.addLine(to:CGPoint(x:320,y:312)); path.addLine(to:CGPoint(x:0,y:312)); path.closeSubpath()
        }
        return path
    }
    private static func fillWater(_ c: CGContext, level: Double) {
        c.drawLinearGradient(water,start:CGPoint(x:160,y:level-3),end:CGPoint(x:160,y:293),
                             options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
    }
    private static func drawBubbles(_ c: CGContext, level: Double, phase: Double) {
        for i in 0..<2 {
            let progress = (phase*0.09+Double(i)*0.51).truncatingRemainder(dividingBy:1)
            let y = 275-(276-level)*progress
            let x = (i==0 ? 109.0 : 200.0)+sin(progress*6+Double(i))*2
            let radius = i==0 ? 2.2 : 1.5
            c.setStrokeColor(color(0.95,1,0.94,0.74 * sin(.pi*progress)))
            c.setLineWidth(1.25); c.strokeEllipse(in:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
        }
    }
    private static func drawWater(_ c: CGContext, glass: GlassArt, level: Double, phase: Double, deepCut: CGFloat?) {
        c.saveGState()
        if let cut = deepCut {
            c.clip(to:CGRect(x:0,y:level-8,width:sheet.width,height:cut-level+8))
        }
        c.addPath(glass.waterCavity); c.clip()
        c.setFillColor(rearWater)
        c.addPath(wave(level:level-2.6,phase:phase+0.34,closed:true)); c.fillPath()
        c.saveGState()
        let surface = wave(level:level,phase:phase,closed:false)
        c.addPath(surface)
        c.addLine(to:CGPoint(x:320,y:312)); c.addLine(to:CGPoint(x:0,y:312)); c.closePath(); c.clip()
        fillWater(c,level:level)
        drawBubbles(c,level:level,phase:phase)
        c.restoreGState()
        c.setLineCap(.round); c.setLineWidth(1.45); c.setStrokeColor(waveEdge)
        c.addPath(surface); c.strokePath()
        c.setLineWidth(1.8); c.setStrokeColor(waveHighlight)
        for range in [99...117,191...202] {
            c.beginPath()
            for x in range {
                let p=CGPoint(x:Double(x),y:waveY(Double(x),level-1.0,phase))
                if x == range.lowerBound { c.move(to:p) } else { c.addLine(to:p) }
            }
            c.strokePath()
        }
        c.restoreGState()
        if let cut = deepCut {
            c.saveGState()
            c.clip(to:CGRect(x:100,y:cut,width:110,height:280-cut))
            c.addPath(glass.waterCavity); c.clip()
            drawBubbles(c,level:level,phase:phase)
            c.restoreGState()
        }
    }
    private static func strokeTick(_ c: CGContext, at point: CGPoint, width: CGFloat, ink: CGColor, offsetY: CGFloat = 0) {
        let y = point.y + offsetY
        c.setLineWidth(width)
        c.setStrokeColor(ink)
        c.move(to: CGPoint(x:point.x - 10.5, y:y))
        c.addLine(to: CGPoint(x:point.x, y:y))
        c.strokePath()
    }
    private static func drawMarks(in c: CGContext, glass: GlassArt) {
        for point in glass.ticks {
            strokeTick(c, at:point, width:4.9, ink:tickRim, offsetY:0.4)
            strokeTick(c, at:point, width:3.2, ink:tickInk)
        }
    }
    static func draw(_ c: CGContext, in size: CGSize, glass: GlassArt, fish: FishArt,
                     height: Double, phase: Double, pulse: TidePulse?, now: Date,
                     jumpEnabled: Bool, reduceMotion: Bool, playTime: TimeInterval? = nil,
                     overflow: TideOverflow? = nil, retreat: TideRetreat? = nil) {
        c.saveGState()
        defer { c.restoreGState() }
        c.concatenate(transform(in:size))
        c.interpolationQuality = .medium
        c.setLineJoin(.round); c.setLineCap(.round)
        let layers = layers(for:glass,in:c)
        let glassRect = layers?.rect ?? sheet
        let front = layers?.front ?? glass.front
        let level=glass.surface(at:height)
        let base = layers.flatMap { settledBack($0,glass:glass,level:level) }
        image(base?.image ?? layers?.back ?? glass.back,in:glassRect,on:c)
        let t=reduceMotion ? 1.1 : phase
        drawWater(c,glass:glass,level:level,phase:t,deepCut:base?.cut)
        BottleOverflow.drawMouth(in:c,level:level,phase:t)
        let swim=t*swimRate
        let depth=283-level
        let availableHeight = min(63.0, depth * 0.80)
        let scale = min(88.0 / Double(fish.image.width), availableHeight / Double(fish.image.height))
        let w=Double(fish.image.width)*scale, h=Double(fish.image.height)*scale
        let motion=reduceMotion ? 0.0 : 1.0
        let cruise = reduceMotion ? FishTurn.still : FishTurn.cruising(at:swim)
        let baseY = level + depth*0.51
        let clearance = max(0,min(baseY-level,283-baseY)-h/2)
        let arc = min(6,clearance*0.43)
        var x=160+sin(swim)*(11+height*4.4)*motion
        var y=baseY+(arc*cos(swim)+1.15*sin(swim*1.7))*motion
        let bank = 0.14*min(1,clearance/15)*pow(sin(swim),3)*cruise.heading
        var tilt=(cos(swim*1.71)*0.031 + bank)*motion
        let fishSize = CGSize(width:w,height:h)
        let play = playTime.map { BubblePlay(seconds:$0,level:level,fishSize:fishSize,reduceMotion:reduceMotion) }
        let splash = play == nil ? MouthSplash(now:now,overflow:overflow,retreat:retreat,pulse:pulse,
            jumps:jumpEnabled,reduceMotion:reduceMotion,fishSize:fishSize,waterY:level,
            restY:GlassArt.mouthY + brimSwimDepth,apexY:jumpApexY,entrySide:{ elapsed in
                // The belly is tilted on re-entry. The low side pushes water first.
                cos(swim-elapsed*phaseRate*swimRate) < 0 ? -1 : 1
            }) : nil
        if let play { x=play.fish.x; y=play.fish.y; tilt=play.tilt }
        var leap=0.0
        if jumpEnabled && !reduceMotion && play == nil {
            let approach = min(1,max(0,height - 3))
            y += (level + brimSwimDepth - y) * approach
            x += (160 - x) * approach * 0.82
            if let f = TideOverflow.jumpFraction(at:now,pulse:pulse,overflow:overflow,finishingJump:retreat?.finishingJump) {
                leap=4*f*(1-f)
                y += (jumpApexY-y)*leap
                x+=(160-x)*min(1,leap*1.65)
                tilt+=0.23*sin(2*Double.pi*f)*cruise.heading
            }
        }
        // The far half of the rolled rim goes behind anything passing through the opening.
        let splitRim = leap > 0 || splash != nil
        let rimPixel = c.convertToDeviceSpace(CGPoint(x:160,y:GlassArt.mouthY))
        let rimY = c.convertToUserSpace(CGPoint(x:rimPixel.x,y:rimPixel.y.rounded())).y
        if splitRim {
            c.saveGState()
            c.clip(to:CGRect(x:0,y:0,width:sheet.width,height:rimY))
            image(front,in:glassRect,on:c)
            c.restoreGState()
        }
        splash?.draw(in:c,foreground:false)
        c.saveGState()
        if leap == 0 { c.addPath(glass.cavity); c.clip() }
        c.translateBy(x:x,y:y); c.rotate(by:tilt)
        fish.draw(in:c,size:fishSize,turn:play?.turn ?? cruise)
        c.restoreGState()
        if let play {
            c.saveGState()
            c.addPath(glass.cavity); c.clip()
            play.draw(in:c)
            c.restoreGState()
        }
        c.saveGState()
        if splitRim { c.clip(to:CGRect(x:0,y:rimY,width:sheet.width,height:sheet.height-rimY)) }
        image(front,in:glassRect,on:c)
        c.restoreGState()
        splash?.draw(in:c,foreground:true)
        if layers == nil { drawMarks(in:c,glass:glass) }
        if let pulse, (1...glass.ticks.count).contains(pulse.crossing.mark) {
            let strength = pulse.brightness(at:now,reduceMotion:reduceMotion)
            if strength > 0.01 {
                let p=glass.ticks[pulse.crossing.mark-1]
                for (width,alpha) in [(9.0,0.27),(4.0,1.0)] {
                    strokeTick(c, at:p, width:width, ink:color(1,0.71,0.29,strength*alpha))
                }
            }
        }
    }
}
