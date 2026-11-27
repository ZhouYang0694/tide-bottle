import CoreGraphics
import Foundation
import ImageIO

@main
enum PackFishPoses {
    static func main() throws {
        let folder = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let sheets = try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
            .filter { $0.lastPathComponent.hasSuffix("-turn.png") }
        for source in sheets {
            guard let file = CGImageSourceCreateWithURL(source as CFURL,nil),
                  let image = CGImageSourceCreateImageAtIndex(file,0,nil),
                  image.width.isMultiple(of:FishPoseSheet.columns), image.height.isMultiple(of:FishPoseSheet.rows),
                  let bitmap = CGContext(data:nil,width:image.width,height:image.height,bitsPerComponent:8,bytesPerRow:0,
                                         space:FishPoseSheet.space,bitmapInfo:FishPoseSheet.format.rawValue),
                  let bytes = bitmap.data else { throw CocoaError(.fileReadCorruptFile) }
            bitmap.setBlendMode(.copy)
            bitmap.interpolationQuality = .none
            bitmap.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
            let width = image.width/FishPoseSheet.columns, height = image.height/FishPoseSheet.rows
            var packed = Data(capacity:width*height*4*FishPoseSheet.count)
            for i in 0..<FishPoseSheet.count {
                let x = (i % FishPoseSheet.columns)*width, y = (i / FishPoseSheet.columns)*height
                for row in y..<(y+height) {
                    let start = bytes.advanced(by:row*bitmap.bytesPerRow+x*4).assumingMemoryBound(to:UInt8.self)
                    packed.append(start,count:width*4)
                }
            }
            try packed.write(to:source.deletingPathExtension().appendingPathExtension("bgra"),options:.atomic)
        }
    }
}
