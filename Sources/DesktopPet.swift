import AppKit

@MainActor
final class PetWindow: NSPanel {
    var visibilityChanged: (() -> Void)?
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func orderFrontRegardless() {
        super.orderFrontRegardless()
        visibilityChanged?()
    }
    override func orderOut(_ sender: Any?) {
        super.orderOut(sender)
        visibilityChanged?()
    }
}

@MainActor
final class PetSurface: NSView {
    let monitor: TideMonitor
    let assets: PetAssets
    let preferences: PetPreferences
    var showSettings: (() -> Void)?
    var makeMenu: (() -> NSMenu)?
    var moveTo: ((CGPoint) -> Void)?
    var didMove: (() -> Void)?
    private var dragOrigin: (mouse: CGPoint, window: CGPoint)?
    private struct Frame {
        let date: Date
        let phase: Double
        let tide: TideFrame
        let playTime: TimeInterval?
    }
    private var scheduled: Frame?
    private let canvas = PetCanvas()
    fileprivate var trackingDrag: Bool { dragOrigin != nil }
    fileprivate var reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override var wantsUpdateLayer: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    init(monitor:TideMonitor, assets:PetAssets, preferences:PetPreferences) {
        self.monitor=monitor; self.assets=assets; self.preferences=preferences
        super.init(frame:.zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(localized("Tide Bottle"))
        setAccessibilityHelp(localized("Double-click to open settings. Drag the glass to move the bottle."))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        refreshAppearance()
    }
    func overGlass(_ point: CGPoint) -> Bool {
        PetDrawing.contains(point,size:bounds.size,glass:assets.glass(preferences.appearance.bottle))
    }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { showSettings?(); return true }
    override func hitTest(_ point:NSPoint) -> NSView? {
        overGlass(convert(point,from:superview)) ? self : nil
    }
    private func frame(at uptime: TimeInterval) -> Frame {
        let now = Date()
        return Frame(date:now,phase:uptime*PetDrawing.phaseRate,tide:monitor.display(at:now),
                     playTime:monitor.leisureStart.map { now.timeIntervalSince($0) })
    }
    fileprivate func refreshAppearance() {
        scheduled = nil
        canvas.invalidate()
        needsDisplay = true
    }
    fileprivate func advance(at uptime: TimeInterval) {
        let next = frame(at:uptime)
        if reducedMotion, let old = scheduled, old.tide.height == next.tide.height,
           old.tide.pulse == nil, next.tide.pulse == nil, old.tide.overflow?.began == next.tide.overflow?.began,
           (old.playTime == nil) == (next.playTime == nil) { return }
        scheduled = next
        needsDisplay = true
    }
    override func updateLayer() {
        guard let layer, let window else { return }
        let sample = scheduled ?? frame(at:ProcessInfo.processInfo.systemUptime)
        let appearance = preferences.appearance, glass = assets.glass(appearance.bottle)
        let area = PetDrawing.animatedBounds(in:bounds.size,glass:glass,state:sample.tide,playing:sample.playTime != nil)
        let scale = window.backingScaleFactor
        guard let image = canvas.image(size:bounds.size,scale:scale,changing:area,draw:{ context in
            paint(sample, in:context, glass:glass)
        }) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contentsScale = scale
        layer.contents = image
        CATransaction.commit()
    }
    private func paint(_ sample: Frame, in c: CGContext, glass: GlassArt) {
        let state = sample.tide, appearance = preferences.appearance
        PetDrawing.draw(c,in:bounds.size,glass:glass,fish:assets.fish(appearance.fish),
                        height:state.height,phase:sample.phase,pulse:state.pulse,
                        now:sample.date,jumpEnabled:appearance.jump,reduceMotion:reducedMotion,
                        playTime:sample.playTime,overflow:state.overflow,retreat:state.retreat)
    }
    override func draw(_ dirtyRect:NSRect) {
        guard let c=NSGraphicsContext.current?.cgContext else { return }
        c.saveGState()
        defer { c.restoreGState() }
        c.clip(to:dirtyRect)
        c.clear(dirtyRect)
        paint(scheduled ?? frame(at:ProcessInfo.processInfo.systemUptime),in:c,glass:assets.glass(preferences.appearance.bottle))
    }
    override func rightMouseDown(with event:NSEvent) {
        dragOrigin=nil
        if let menu=makeMenu?() { NSMenu.popUpContextMenu(menu,with:event,for:self) }
    }
    override func mouseDown(with event:NSEvent) {
        guard let window else { return }
        if event.modifierFlags.contains(.control) { rightMouseDown(with:event); return }
        if event.clickCount == 2 { dragOrigin=nil; showSettings?(); return }
        dragOrigin=(NSEvent.mouseLocation,window.frame.origin)
    }
    override func mouseDragged(with event:NSEvent) {
        guard let start=dragOrigin else { return }
        let p=NSEvent.mouseLocation
        moveTo?(CGPoint(x:start.window.x+p.x-start.mouse.x,y:start.window.y+p.y-start.mouse.y))
    }
    override func mouseUp(with event:NSEvent) {
        if let initial=dragOrigin, initial.window != window?.frame.origin { didMove?() }
        dragOrigin=nil
    }
}

@MainActor
final class DesktopPet: NSObject {
    let window: PetWindow
    let view: PetSurface
    private let prefs: PetPreferences
    private let defaults: UserDefaults
    private var timer: Timer?
    private var shown = false
    private var lastSlowFrame=0.0
    private var oldHeight: Double = 0

    init(monitor:TideMonitor,assets:PetAssets,preferences:PetPreferences,defaults:UserDefaults = .standard) {
        self.prefs=preferences; self.defaults=defaults
        view=PetSurface(monitor:monitor,assets:assets,preferences:preferences)
        window=PetWindow(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        super.init()
        window.title=localized("Tide Bottle")
        // Artwork and canvas are sRGB. Let the window server handle the display profile.
        window.colorSpace = .sRGB
        window.isOpaque=false; window.backgroundColor = .clear; window.hasShadow=false
        window.level = .floating; window.hidesOnDeactivate=false; window.isReleasedWhenClosed=false
        window.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
        window.isExcludedFromWindowsMenu=true; window.becomesKeyOnlyIfNeeded=true
        window.ignoresMouseEvents=true
        window.contentView=view
        view.moveTo={ [weak self] pos in self?.drag(to:pos) }
        view.didMove={ [weak self] in self?.savePosition() }
        preferences.didChange={ [weak self] in
            guard let self else { return }
            if self.oldHeight != self.prefs.appearance.height { self.place() }
            self.view.refreshAppearance()
        }
        window.visibilityChanged = { [weak self] in self?.updateAnimationClock() }
        monitor.suspensionChanged = { [weak self] in self?.updateAnimationClock() }
        NotificationCenter.default.addObserver(self,selector:#selector(updateAnimationClock),name:NSWindow.didChangeOcclusionStateNotification,object:window)
        NotificationCenter.default.addObserver(self,selector:#selector(screenChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(motionChanged),name:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil)
    }
    func show() {
        shown = true
        place()
        window.orderFrontRegardless()
        view.needsDisplay=true
        updateAnimationClock()
    }
    @objc private func updateAnimationClock() {
        guard shown, window.isVisible, window.occlusionState.contains(.visible), !view.monitor.suspended else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        view.refreshAppearance()
        frameTick()
        let clock=Timer(timeInterval:PetDrawing.frameInterval,repeats:true){ [weak self] _ in
            MainActor.assumeIsolated { self?.frameTick() }
        }
        clock.tolerance=0.004
        timer=clock; RunLoop.main.add(clock,forMode:.common)
    }
    func stop() {
        shown = false
        timer?.invalidate(); timer=nil
        view.monitor.suspensionChanged = nil
        NotificationCenter.default.removeObserver(self); NSWorkspace.shared.notificationCenter.removeObserver(self)
        window.orderOut(nil)
    }
    @objc private func screenChanged() { place(); view.refreshAppearance() }
    @objc private func motionChanged() {
        view.reducedMotion=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        view.refreshAppearance()
    }
    private func displayID(_ screen:NSScreen) -> String {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue ?? ""
    }
    private var savedScreen:NSScreen? {
        NSScreen.screens.first { displayID($0) == defaults.string(forKey:"pet.screen") } ?? NSScreen.main ?? NSScreen.screens.first
    }
    private func place() {
        guard let screen=savedScreen else { return }
        oldHeight=prefs.appearance.height
        let scale=oldHeight/PetDrawing.bottleHeight, v=PetDrawing.viewport
        let size=CGSize(width:(v.width*scale).rounded(),height:(v.height*scale).rounded())
        let frame=screen.visibleFrame.insetBy(dx:8,dy:8)
        let rx=(defaults.object(forKey:"pet.relativeX") as? NSNumber)?.doubleValue ?? 0.985
        let ry=(defaults.object(forKey:"pet.relativeY") as? NSNumber)?.doubleValue ?? 0.025
        let x=frame.minX+max(0,frame.width-size.width)*min(1,max(0,rx))
        let y=frame.minY+max(0,frame.height-size.height)*min(1,max(0,ry))
        window.setFrame(CGRect(origin:CGPoint(x:x.rounded(),y:y.rounded()),size:size),display:true)
    }
    func resetToCorner() {
        for key in ["pet.screen","pet.relativeX","pet.relativeY"] { defaults.removeObject(forKey:key) }
        place(); window.orderFrontRegardless()
    }
    private func drag(to pos:CGPoint) {
        let screen=NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? window.screen
        guard let area=screen?.visibleFrame.insetBy(dx:6,dy:6) else { return }
        let x=max(area.minX,min(pos.x,area.maxX-window.frame.width))
        let y=max(area.minY,min(pos.y,area.maxY-window.frame.height))
        window.setFrameOrigin(CGPoint(x:x.rounded(),y:y.rounded()))
    }
    private func savePosition() {
        guard let screen=window.screen else { return }
        let area=screen.visibleFrame.insetBy(dx:8,dy:8), f=window.frame
        defaults.set(displayID(screen),forKey:"pet.screen")
        defaults.set((f.minX-area.minX)/max(1,area.width-f.width),forKey:"pet.relativeX")
        defaults.set((f.minY-area.minY)/max(1,area.height-f.height),forKey:"pet.relativeY")
    }
    private func frameTick() {
        guard window.isVisible, window.occlusionState.contains(.visible), !view.monitor.suspended else {
            updateAnimationClock()
            return
        }
        if !view.trackingDrag {
            let mouse=NSEvent.mouseLocation
            let inside = window.frame.contains(mouse) && view.overGlass(view.convert(window.convertPoint(fromScreen:mouse),from:nil))
            if window.ignoresMouseEvents == inside { window.ignoresMouseEvents = !inside }
        }
        let uptime=ProcessInfo.processInfo.systemUptime
        if !view.reducedMotion || uptime-lastSlowFrame >= 0.2 {
            view.advance(at:uptime); lastSlowFrame=uptime
        }
    }
}
