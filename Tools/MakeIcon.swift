import AppKit
import ImageIO
import UniformTypeIdentifiers

@main
enum MakeIcon {
    @MainActor static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1])
        let assets = try PetAssets(resources: URL(fileURLWithPath: CommandLine.arguments[2]))
        var chunks = Data()
        func big(_ value: Int) -> Data {
            var number = UInt32(value).bigEndian
            return withUnsafeBytes(of: &number) { Data($0) }
        }
        let types = [16: ["icp4","ic11"], 32: ["icp5","ic12"], 128: ["ic07","ic13"],
                     256: ["ic08","ic14"], 512: ["ic09","ic10"]]
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let d = base * scale
                let color = CGColorSpace(name: CGColorSpace.sRGB)!
                let ctx = CGContext(data: nil, width: d, height: d, bitsPerComponent: 8, bytesPerRow: 0, space: color,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                let s = CGFloat(d) / 192
                ctx.translateBy(x: 0, y: CGFloat(d)); ctx.scaleBy(x: s, y: -s)
                let tile = CGPath(roundedRect: CGRect(x: 9, y: 9, width: 174, height: 174), cornerWidth: 39, cornerHeight: 39, transform: nil)
                ctx.setFillColor(BottleArt.ink(0.87, 0.93, 0.85)); ctx.addPath(tile); ctx.fillPath()
                ctx.setStrokeColor(BottleArt.ink(0.61, 0.72, 0.62)); ctx.setLineWidth(1.2); ctx.addPath(tile); ctx.strokePath()
                ctx.translateBy(x: 28, y: -27)
                PetDrawing.draw(ctx, in: CGSize(width:136,height:200), glass:assets.glass(.globe), fish:assets.fish(.goldfish),
                                height:1.85, phase:1, pulse:nil, now:.distantPast, jumpEnabled:false, reduceMotion:true)
                let png = NSMutableData()
                let dst = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil)!
                CGImageDestinationAddImage(dst, ctx.makeImage()!, nil)
                guard CGImageDestinationFinalize(dst) else { throw CocoaError(.fileWriteUnknown) }
                chunks.append(contentsOf: types[base]![scale-1].utf8)
                chunks.append(big(8 + png.length))
                chunks.append(png as Data)
            }
        }
        var container = Data("icns".utf8)
        container.append(big(8 + chunks.count))
        container.append(chunks)
        try container.write(to: output, options: .atomic)
    }
}
