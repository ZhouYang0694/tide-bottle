import CoreGraphics
import Foundation

enum FishPoseSheet {
    static let columns = 11
    static let rows = 3
    static let count = columns*rows
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static let format = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue))

    // The build packs each cel as contiguous premultiplied BGRA rows. Image
    // providers retain the read-only mapping even if a skin changes mid-draw.
    static func mappedFrames(at url: URL, width: Int, height: Int) -> [CGImage]? {
        let stride = width*height*4
        guard let mapping = try? NSData(contentsOf:url,options:.alwaysMapped), mapping.length == count*stride else { return nil }
        var frames: [CGImage] = []
        for i in 0..<count {
            let owner = Unmanaged.passRetained(mapping)
            guard let provider = CGDataProvider(dataInfo:owner.toOpaque(), data:mapping.bytes.advanced(by:i*stride), size:stride,
                releaseData:{ owner, _, _ in
                    if let owner { Unmanaged<NSData>.fromOpaque(owner).release() }
                }) else { owner.release(); return nil }
            guard let frame = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                space:space,bitmapInfo:format,provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return nil }
            frames.append(frame)
        }
        return frames
    }
}

extension CGImage {
    // For a custom picture or an unbuilt source directory, detach from ImageIO once.
    func animationBitmap() -> CGImage {
        guard let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: FishPoseSheet.space, bitmapInfo:FishPoseSheet.format.rawValue)
        else { return self }
        c.setBlendMode(.copy)
        c.interpolationQuality = .none
        c.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage() ?? self
    }
}

struct FishTurn {
    let progress: Double
    let startsMirrored: Bool

    static let still = FishTurn(progress: 0, startsMirrored: false)

    static func eased(_ value: Double) -> Double {
        let t = min(1, max(0, value))
        return t*t*(3-2*t)
    }

    static func cruising(at phase: Double) -> FishTurn {
        let returning = sin(phase) >= 0
        let velocity = (returning ? -1.0 : 1.0)*cos(phase)
        return FishTurn(progress: min(1, max(0, 0.5 + velocity/0.87)), startsMirrored: returning)
    }

    var heading: Double { (startsMirrored ? -1.0 : 1.0)*cos(.pi*progress) }
}

@MainActor
struct FishArt {
    let image: CGImage
    private let poses: [CGImage]
    init(_ image: CGImage, strip: CGImage? = nil, packedAt url: URL? = nil) {
        self.image = image.animationBitmap()
        let cols = FishPoseSheet.columns, rows = FishPoseSheet.rows
        if let strip, strip.width.isMultiple(of: cols), strip.height.isMultiple(of: rows) {
            let w = strip.width/cols, h = strip.height/rows
            if let url, let frames = FishPoseSheet.mappedFrames(at:url,width:w,height:h) { poses = frames; return }
            let pixels = strip.animationBitmap()
            poses = (0..<(cols*rows)).compactMap { i in
                pixels.cropping(to: CGRect(x: i%cols*w, y: i/cols*h, width: w, height: h))?.animationBitmap()
            }
        } else {
            poses = []
        }
    }

    func draw(in c: CGContext, size: CGSize, turn: FishTurn) {
        let rect = CGRect(x: -size.width/2, y: -size.height/2, width: size.width, height: size.height)
        let p = min(1, max(0, turn.progress))
        c.saveGState()
        defer { c.restoreGState() }
        c.scaleBy(x: turn.startsMirrored ? -1 : 1, y: -1)
        if p == 0 || p == 1 {
            if p == 1 { c.scaleBy(x: -1, y: 1) }
            c.draw(image, in: rect)
        } else if poses.count == FishPoseSheet.count {
            // Hold one complete inked drawing until the next one. Piling up
            // neighbouring cels would double the eyes and the outline on fast actions.
            let bank = sin(2 * .pi*p)
            c.translateBy(x: -0.019*size.width*bank, y: 0.026*size.height*sin(.pi*p))
            c.rotate(by: -0.073*bank)
            let index = Int((p*Double(poses.count-1)).rounded())
            c.draw(poses[index], in: rect)
        } else {
            // Imported art has only one drawing. Bank the entire picture as a
            // unit and change sides on the quick passing beat.
            let bend = sin(.pi*p)
            let side = p < 0.5 ? 1.0 : -1.0
            c.translateBy(x: -0.042*size.width*sin(2 * .pi*p), y: 0.050*size.height*bend)
            c.rotate(by: -0.15*sin(2 * .pi*p))
            c.scaleBy(x: side*(1-0.32*bend*bend), y: 1+0.035*bend)
            c.draw(image, in: rect)
        }
    }
}
