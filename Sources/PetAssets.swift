import AppKit
import Combine
import ImageIO
import UniformTypeIdentifiers

enum BottleSkin: String, CaseIterable, Codable, Identifiable {
    case shoulder = "T001", square = "T006", globe = "T010"
    var id: Self { self }
    var name: String {
        switch self { case .shoulder: return localized("Round-shoulder jar"); case .square: return localized("Square-shoulder jar"); case .globe: return localized("Round-bottom jar") }
    }
}
enum FishSkin: String, CaseIterable, Codable, Identifiable {
    case puffer = "F01", goldfish = "F02", ray = "F08", custom
    var id: Self { self }
    var name: String {
        switch self { case .puffer: return localized("Cloud puffer"); case .goldfish: return localized("Calico goldfish"); case .ray: return localized("Pudding ray"); case .custom: return localized("My fish") }
    }
}
struct PetAppearance: Codable, Equatable {
    var bottle = BottleSkin.globe
    var fish = FishSkin.goldfish
    var height = 144.0
    var jump = true
}
@MainActor
final class PetPreferences: ObservableObject {
    private let defaults: UserDefaults
    @Published var settingsTab = 2
    @Published var interfaceLanguage: InterfaceLanguage {
        didSet { interfaceLanguage.save(in:defaults) }
    }
    @Published var appearance: PetAppearance {
        didSet {
            if let data = try? JSONEncoder().encode(appearance) { defaults.set(data, forKey: "pet.appearance.v1") }
            didChange?()
        }
    }
    var didChange: (() -> Void)?
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        interfaceLanguage = InterfaceLanguage.selection(in:defaults,domain:Bundle.main.bundleIdentifier ?? "local.moyuxiaopiao.tidebottle")
        var value = defaults.data(forKey: "pet.appearance.v1").flatMap { try? JSONDecoder().decode(PetAppearance.self, from: $0) } ?? PetAppearance()
        value.height = min(230, max(84, value.height))
        appearance = value
    }
}

private struct ShapeData: Decodable {
    let outline, cavity, ticks: [[Double]]
    static func path(_ points: [[Double]]) -> CGPath {
        let path = CGMutablePath()
        for (index, pair) in points.enumerated() {
            let point = CGPoint(x: pair[0], y: pair[1])
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}
struct GlassArt {
    static let mouthY: CGFloat = 29.6
    let back, front: CGImage
    let cavity, waterCavity, outline: CGPath
    let ticks: [CGPoint]

    func surface(at height: Double) -> CGFloat {
        let lowTideY: CGFloat = 217
        guard height > 0 else { return lowTideY }
        if height >= Double(ticks.count) {
            let top = ticks[ticks.count - 1].y
            return top + (Self.mouthY - top) * min(1,height - Double(ticks.count))
        }
        let index = Int(height)
        let lower = index == 0 ? lowTideY : ticks[index - 1].y
        return lower + (ticks[index].y - lower) * (height - Double(index))
    }
}
enum PetAssetError: LocalizedError {
    case missing, invalid, invisible
    var errorDescription: String? {
        switch self {
        case .missing: return localized("The pet artwork is missing. Open the complete app bundle.")
        case .invalid: return localized("This image couldn’t be read. Choose a PNG or WebP file.")
        case .invisible: return localized("This image is fully transparent. Choose one with a visible fish.")
        }
    }
}

@MainActor
final class PetAssets {
    private var glass: [BottleSkin: GlassArt] = [:]
    private var swimmers: [FishSkin: CGImage] = [:]
    private var activeFish: (skin: FishSkin, art: FishArt)?
    private let resources: URL
    private let customFile: URL
    var hasCustom: Bool { swimmers[.custom] != nil }

    init(resources: URL, customFile: URL? = nil) throws {
        self.resources = resources
        self.customFile = customFile ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("桌角潮汐瓶/我的小鱼.png")
        for skin in BottleSkin.allCases {
            let id = skin.rawValue
            let data = try Data(contentsOf: resources.appendingPathComponent(id + ".json"))
            let shape = try JSONDecoder().decode(ShapeData.self, from: data)
            guard shape.ticks.count == 3, shape.ticks.allSatisfy({ $0.count == 2 }),
                  [shape.cavity,shape.outline].allSatisfy({ $0.count > 3 && $0.allSatisfy { $0.count == 2 } })
            else { throw PetAssetError.missing }
            let cavity = ShapeData.path(shape.cavity)
            let waterCavity = CGMutablePath()
            waterCavity.addPath(cavity)
            // The glass illustration's cavity stops behind the front of the rolled rim.
            waterCavity.move(to:CGPoint(x:116,y:GlassArt.mouthY))
            waterCavity.addLine(to:CGPoint(x:116,y:46))
            waterCavity.addLine(to:CGPoint(x:204,y:46))
            waterCavity.addLine(to:CGPoint(x:204,y:GlassArt.mouthY))
            waterCavity.closeSubpath()
            glass[skin] = try GlassArt(back: Self.image(resources.appendingPathComponent(id+"-back.png")),
                                       front: Self.image(resources.appendingPathComponent(id+"-front.png")),
                                       cavity:cavity, waterCavity:waterCavity, outline:ShapeData.path(shape.outline),
                                       ticks:shape.ticks.map { CGPoint(x:$0[0],y:$0[1]) })
        }
        for skin in FishSkin.allCases where skin != .custom {
            swimmers[skin] = try Self.image(resources.appendingPathComponent(skin.rawValue+".png"))
        }
        if FileManager.default.fileExists(atPath: self.customFile.path), let fish = try? Self.image(self.customFile) {
            swimmers[.custom] = fish
        }
    }

    func glass(_ skin: BottleSkin) -> GlassArt { glass[skin]! }

    func fish(_ skin: FishSkin) -> FishArt {
        let selected = swimmers[skin] == nil ? FishSkin.goldfish : skin
        if let activeFish, activeFish.skin == selected { return activeFish.art }
        let strip = selected == .custom ? nil : try? Self.image(resources.appendingPathComponent(selected.rawValue+"-turn.png"))
        let result = FishArt(swimmers[selected]!,strip:strip,packedAt:resources.appendingPathComponent(selected.rawValue+"-turn.bgra"))
        activeFish = (selected,result)
        return result
    }

    private static func image(_ url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache:false] as CFDictionary) else { throw PetAssetError.missing }
        return image
    }

    func importFish(from url: URL) throws {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let rawType = CGImageSourceGetType(src), let type = UTType(rawType as String),
              type.conforms(to: .png) || type.conforms(to: .webP) else { throw PetAssetError.invalid }
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceThumbnailMaxPixelSize:768, kCGImageSourceCreateThumbnailWithTransform:true]
        guard let thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary),
              let mask = CGContext(data:nil,width:thumb.width,height:thumb.height,bitsPerComponent:8,
                                   bytesPerRow:thumb.width*4,space:CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue) else { throw PetAssetError.invalid }
        mask.draw(thumb, in:CGRect(x:0,y:0,width:thumb.width,height:thumb.height))
        guard let bytes = mask.data?.assumingMemoryBound(to: UInt8.self) else { throw PetAssetError.invalid }
        var x0=thumb.width, y0=thumb.height, x1 = -1, y1 = -1
        for y in 0..<thumb.height {
            for x in 0..<thumb.width where bytes[y * mask.bytesPerRow + x*4 + 3] >= 12 {
                x0=min(x0,x); y0=min(y0,y); x1=max(x1,x); y1=max(y1,y)
            }
        }
        guard x1 >= x0, y1 >= y0, let cropped = thumb.cropping(to: CGRect(x:x0,y:y0,width:x1-x0+1,height:y1-y0+1))
        else { throw PetAssetError.invisible }
        let png = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil) else { throw PetAssetError.invalid }
        CGImageDestinationAddImage(dest, cropped, nil)
        guard CGImageDestinationFinalize(dest) else { throw PetAssetError.invalid }
        try FileManager.default.createDirectory(at:customFile.deletingLastPathComponent(),withIntermediateDirectories:true)
        try (png as Data).write(to:customFile,options:.atomic)
        swimmers[.custom] = cropped
        if activeFish?.skin == .custom { activeFish = nil }
    }
}
