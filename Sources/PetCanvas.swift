import CoreGraphics

// A native-format bitmap lets AppKit present one transparent image per frame.
// Quartz snapshots stay immutable while subsequent frames update this canvas.
@MainActor
final class PetCanvas {
    private var bitmap: CGContext?
    private var lastSize: CGSize = .zero
    private var lastScale: CGFloat = 0
    private var lastArea: CGRect?

    func invalidate() {
        lastArea = nil
    }

    func image(size: CGSize, scale: CGFloat, changing area: CGRect, draw: (CGContext) -> Void) -> CGImage? {
        guard size.width > 0, size.height > 0, scale > 0 else { return nil }
        if bitmap == nil || size != lastSize || scale != lastScale {
            let width = Int(ceil(size.width * scale)), height = Int(ceil(size.height * scale))
            guard let next = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,
                                       space:FishPoseSheet.space,bitmapInfo:FishPoseSheet.format.rawValue) else { return nil }
            next.translateBy(x:0,y:CGFloat(height))
            next.scaleBy(x:CGFloat(width)/size.width,y:-CGFloat(height)/size.height)
            bitmap = next
            lastSize = size
            lastScale = scale
            lastArea = nil
        }
        guard let bitmap else { return nil }
        // Include the last presented area, even if AppKit coalesced several ticks.
        let dirty = lastArea.map { $0.union(area) } ?? CGRect(origin:.zero,size:size)
        bitmap.saveGState()
        bitmap.clip(to:dirty)
        bitmap.clear(dirty)
        draw(bitmap)
        bitmap.restoreGState()
        guard let image = bitmap.makeImage() else {
            invalidate()
            return nil
        }
        lastArea = area
        return image
    }
}
