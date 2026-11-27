import SwiftUI

enum RuleSheet: Int, Identifiable {
    case manual, recognized, edit, test
    var id: Int { rawValue }
}

struct RuleMove: Identifiable {
    let rule: WindowRule
    let previous: [WindowRule]
    var id: UUID { rule.id }
}

@MainActor
final class RuleForm: ObservableObject {
    @Published var sheet: RuleSheet?
    @Published var field = WindowRuleField.application
    @Published var action = WindowAction.allowlist
    @Published var keyword = ""
    @Published var website = ""
    @Published var appID = ""
    @Published var selectedKey: WindowKey?
    @Published var options: [TideApp] = []
    @Published var windows: [WindowReader.Choice] = []
    @Published var captured: TideFocus?
    @Published var reading = false
    @Published var lookingUpWindows = false
    @Published var choosingApp = false
    @Published var message: String?
    @Published var pending: RuleMove?
    @Published var sampleTitle = ""
    @Published var sampleDomain = ""
    private(set) var ruleID = UUID()
    private var source: TideMonitor.CaptureSource?
    private var windowRequest = UUID()
    private var listedAppID: String?
    private var editRevision = 0

    func dismiss() {
        windowRequest = UUID()
        source = nil
        captured = nil
        windows = []
        options = []
        pending = nil
        sheet = nil
    }

    private func appOptions(_ monitor: TideMonitor, selected: TideApp?) -> [TideApp] {
        var values = monitor.availableApps() + monitor.archive.windowRules.compactMap(\.app)
        values += [selected,monitor.session.lastExternal?.app].compactMap { $0 }
        values += [TideApp(id:"com.apple.Safari",name:"Safari"),TideApp(id:"com.google.Chrome",name:"Google Chrome")]
        var seen = Set<String>()
        return values.filter { seen.insert($0.id).inserted }.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    func begin(_ mode: RuleSheet, rule: WindowRule? = nil, monitor: TideMonitor) {
        guard !monitor.archive.isLeisure else { dismiss(); return }
        editRevision = monitor.modeRevision
        ruleID = rule?.id ?? UUID()
        source = nil
        listedAppID = nil
        captured = nil
        reading = false
        windowRequest = UUID()
        lookingUpWindows = false
        windows = []
        message = nil
        pending = nil
        choosingApp = false
        field = rule?.field ?? .application
        action = rule?.action ?? .allowlist
        appID = rule?.app?.id ?? ""
        keyword = rule?.field == .title ? rule?.value ?? "" : ""
        website = rule?.field == .domain ? rule?.value ?? "" : ""
        selectedKey = rule?.windowKey
        options = appOptions(monitor,selected:rule?.app)
        sheet = mode
        if mode == .test { useSample(tutorial:false) }
    }

    func recognize(_ origin: TideMonitor.CaptureSource?, monitor: TideMonitor) {
        guard !monitor.archive.isLeisure else { dismiss(); return }
        begin(.recognized,monitor:monitor)
        source = origin
        if let origin {
            captured = TideFocus(app:origin.app,window:origin.key.map { WindowDetails(key:$0) })
            appID = origin.app.id
            options = appOptions(monitor,selected:origin.app)
            refreshCapture(monitor)
        } else { message = localized("Switch to the app you want to detect, then open Tide Bottle settings.") }
    }

    func refreshCapture(_ monitor: TideMonitor) {
        guard sheet == .recognized, let source else { return }
        reading = true
        let request = UUID()
        let oldTitle = captured?.window?.title ?? ""
        let oldDomain = captured?.window?.domain ?? ""
        windowRequest = request
        Task {
            let result = await monitor.captureTarget(source)
            guard windowRequest == request, sheet == .recognized, editRevision == monitor.modeRevision else { return }
            reading = false
            guard let result else {
                captured = nil
                selectedKey = nil
                message = localized("That window closed or is unavailable. Switch to the target window and try again.")
                return
            }
            captured = result
            appID = result.app.id
            selectedKey = result.window?.key
            if keyword.isEmpty || keyword == oldTitle { keyword = result.window?.title ?? "" }
            if website.isEmpty || website == oldDomain { website = result.window?.domain ?? "" }
            message = nil
        }
    }

    func selectBundle(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let app = TideApp(bundleURL:url) else { message = localized("Choose a valid .app bundle."); return }
        options.removeAll { $0.id == app.id }
        options.append(app)
        options.sort { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        selectedKey = nil
        appID = app.id
        message = nil
    }

    func loadWindows(_ monitor: TideMonitor) async {
        guard sheet != .recognized, field == .window, let app = options.first(where:{ $0.id == appID }) else { return }
        let request = UUID()
        windowRequest = request
        lookingUpWindows = true
        let choices = await monitor.windowChoices(for:app)
        guard !Task.isCancelled, request == windowRequest, sheet != nil, field == .window, appID == app.id,
              editRevision == monitor.modeRevision else { return }
        listedAppID = app.id
        windows = choices
        if !choices.contains(where:{ $0.key == selectedKey }) { selectedKey = nil }
        lookingUpWindows = false
    }

    func rule() -> WindowRule? {
        if sheet == .recognized && captured == nil { return nil }
        let app = options.first { $0.id == appID }
        if field == .window {
            guard let selectedKey, (captured?.app.id == appID && selectedKey == captured?.window?.key) || (listedAppID == appID && windows.contains(where:{ $0.key == selectedKey })) else { return nil }
            return WindowRule(id:ruleID,field:.window,app:app,action:action,windowKey:selectedKey)
        }
        if field == .title && sheet == .recognized && keyword.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return nil }
        return WindowRule(id:ruleID,field:field,value:field == .domain ? website : keyword,app:app,action:action)
    }

    func commit(_ rule: WindowRule, monitor: TideMonitor, confirmed: [WindowRule] = []) {
        guard sheet != nil, !monitor.archive.isLeisure, editRevision == monitor.modeRevision else { dismiss(); return }
        switch monitor.saveWindowRule(rule,confirming:confirmed) {
        case .saved: sheet = nil
        case .confirmMove(let previous): pending = RuleMove(rule:rule,previous:previous)
        case .windowClosed: message = localized("This window closed or is unavailable. Choose another window.")
        }
    }

    func test(_ monitor: TideMonitor) {
        begin(.test,monitor:monitor)
        appID = "com.google.Chrome"
    }
    func useSample(tutorial: Bool) {
        appID = "com.google.Chrome"
        sampleDomain = "www.bilibili.com"
        sampleTitle = tutorial ? localized("Swift tutorial · Lesson one") : localized("Weekend travel video")
    }
}
