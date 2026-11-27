import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class TideDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let monitor = TideMonitor()
    let preferences = PetPreferences()
    private let ruleForm = RuleForm()
    private let assets: PetAssets
    private var pet: DesktopPet?
    private var item: NSStatusItem?
    private var settings: NSWindow?
    private var previousIcon = -1

    init(assets: PetAssets) { self.assets=assets }

    func applicationDidFinishLaunching(_ notification:Notification) {
        if preferences.appearance.fish == .custom && !assets.hasCustom { preferences.appearance.fish = .goldfish }
        let pet=DesktopPet(monitor:monitor,assets:assets,preferences:preferences)
        self.pet=pet
        pet.view.showSettings = { [weak self] in self?.showSettings() }
        pet.view.makeMenu = { [weak self] in self?.petMenu() ?? NSMenu() }
        let status=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item=status
        let menu=NSMenu(); menu.delegate=self; status.menu=menu
        status.button?.setAccessibilityLabel(localized("Tide Bottle"))
        status.button?.toolTip=localized("Tide Bottle")
        monitor.indicatorChanged={ [weak self] in self?.updateIcon() }
        monitor.start(); updateIcon(); pet.show()
        if !UserDefaults.standard.bool(forKey:"pet.intro.v2") || CommandLine.arguments.contains("--demo") {
            UserDefaults.standard.set(true,forKey:"pet.intro.v2")
            monitor.preview(true)
        }
    }
    private func updateIcon() {
        let leisure = monitor.archive.isLeisure
        item?.button?.toolTip = localized("Tide Bottle · %@", leisure ? localized("Play mode") : monitor.archive.activeProfile.displayName)
        let height=monitor.display(at:Date()).height, key=leisure ? -2 : Int(height*5)
        guard key != previousIcon else { return }
        previousIcon=key
        item?.button?.image = leisure ? NSImage(systemSymbolName:"sparkles",accessibilityDescription:localized("Play mode")) :
            BottleArt.statusImage(height:height,pulse:nil,brightness:0)
    }
    private func populate(_ menu:NSMenu) {
        menu.removeAllItems()
        func add(_ title:String,_ selector:Selector,_ key:String="") {
            let item=NSMenuItem(title:title,action:selector,keyEquivalent:key)
            item.target=self; menu.addItem(item)
        }
        add(localized("Settings…"),#selector(showSettings),",")
        let modes = NSMenuItem(title:localized("Work profiles"),action:nil,keyEquivalent:"")
        let submenu = NSMenu()
        for profile in monitor.archive.profiles {
            let entry = NSMenuItem(title:profile.displayName,action:#selector(switchProfile(_:)),keyEquivalent:"")
            entry.target = self
            entry.representedObject = profile.id
            entry.state = !monitor.archive.isLeisure && profile.id == monitor.archive.activeProfileID ? .on : .off
            submenu.addItem(entry)
        }
        modes.submenu=submenu; menu.addItem(modes)
        add(monitor.archive.isLeisure ? localized("Return to “%@”", monitor.archive.activeProfile.displayName) : localized("Enter play mode"),#selector(play))
        if !monitor.archive.isLeisure {
            add(localized("Add from window…"),#selector(addDetectedRule))
            add(monitor.previewStart == nil ? localized("Preview a tide cycle") : localized("End preview"),#selector(demo))
            add(monitor.restRemaining > 0 ? localized("End break early") : localized("Take a 5-minute break"),#selector(rest))
        }
        menu.addItem(.separator())
        add(localized("Move to the bottom-right corner"),#selector(resetPosition))
        add(localized("Quit Tide Bottle"),#selector(quit),"q")
    }
    private func petMenu() -> NSMenu { let menu=NSMenu(); populate(menu); return menu }
    func menuNeedsUpdate(_ menu:NSMenu) { populate(menu) }
    @objc private func switchProfile(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { monitor.selectProfile(id) }
    }
    @objc private func play() { monitor.toggleLeisure() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func rest() {
        if monitor.previewStart != nil { monitor.preview(false) }
        monitor.toggleRest()
    }
    @objc private func resetPosition() { pet?.resetToCorner() }
    @objc private func demo() {
        settings?.orderOut(nil)
        pet?.window.orderFrontRegardless()
        monitor.preview(monitor.previewStart == nil)
    }
    @objc private func addDetectedRule() {
        let source = monitor.captureSource()
        preferences.settingsTab = 2
        showSettings()
        ruleForm.recognize(source,monitor:monitor)
    }
    @objc func showSettings() {
        monitor.rememberFrontWindow()
        if settings == nil {
            let root=PetSettings(monitor:monitor,prefs:preferences,assets:assets,ruleForm:ruleForm,
                importFish:{ [weak self] in self?.chooseFish() },
                playDemo:{ [weak self] in self?.demo() },resetPosition:{ [weak self] in self?.resetPosition() })
            let win=NSWindow(contentRect:NSRect(x:0,y:0,width:750,height:552),
                styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
            win.title=localized("Tide Bottle Settings"); win.isReleasedWhenClosed=false
            win.titleVisibility = .hidden; win.titlebarAppearsTransparent = true
            win.isOpaque=false; win.backgroundColor = .clear
            win.contentView=NSHostingView(rootView:root)
            win.contentMinSize=NSSize(width:650,height:460); win.center()
            settings=win
        }
        NSApp.activate(ignoringOtherApps:true)
        settings?.deminiaturize(nil); settings?.makeKeyAndOrderFront(nil)
    }
    private func chooseFish() {
        guard let window=settings else { return }
        let panel=NSOpenPanel()
        panel.title=localized("Choose a fish image"); panel.prompt=localized("Use this fish"); panel.allowedContentTypes=[.png,.webP]
        panel.canChooseDirectories=false; panel.allowsMultipleSelection=false
        panel.beginSheetModal(for:window) { [weak self] response in
            guard response == .OK,let url=panel.url,let self else { return }
            do {
                try self.assets.importFish(from:url)
                self.preferences.appearance.fish = .custom
            } catch {
                let alert=NSAlert(); alert.messageText=localized("Couldn’t use this fish image"); alert.informativeText=error.localizedDescription
                alert.beginSheetModal(for:window)
            }
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        pet?.window.orderFrontRegardless()
        return false
    }
    func applicationWillTerminate(_ notification:Notification) { pet?.stop(); monitor.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { false }
}

@main
enum TideBottleApplication {
    @MainActor static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        do {
            guard let root=Bundle.main.resourceURL else { throw PetAssetError.missing }
            let assets=try PetAssets(resources:root.appendingPathComponent("PetArt"))
            let delegate=TideDelegate(assets:assets)
            app.delegate=delegate
            withExtendedLifetime(delegate){ app.run() }
        } catch {
            let alert=NSAlert(); alert.messageText=localized("Tide Bottle couldn’t start"); alert.informativeText=error.localizedDescription
            alert.runModal()
        }
    }
}
