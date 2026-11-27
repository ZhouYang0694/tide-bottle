import ApplicationServices
import AppKit
import Darwin

enum WindowReader {
    static let browsers: Set<String> = ["com.apple.Safari", "com.google.Chrome"]

    static var trusted: Bool { AXIsProcessTrusted() }

    static func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private static func attribute(_ item: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func element(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func address(_ value: CFTypeRef?) -> String? {
        if let url = value as? URL { return url.absoluteString }
        return value as? String
    }

    struct Choice: Identifiable, Equatable {
        let key: WindowKey
        var title: String
        var id: WindowKey { key }
        var name: String { title.isEmpty ? localized("Window #%@", String(key.number)) : title + "  ·  #" + String(key.number) }
    }
    private struct Record {
        let key: WindowKey
        let bounds: CGRect
        let visible: Bool
        let name: String
    }

    private static func startTime(_ pid: pid_t) -> UInt64? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
        if proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size {
            return info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec
        }
        return NSRunningApplication(processIdentifier:pid)?.launchDate.map { UInt64(max(0, $0.timeIntervalSince1970 * 1_000_000)) }
    }
    private static func records(pid: pid_t, onScreen: Bool, names: Bool = false) -> [Record] {
        guard let start = startTime(pid),
              let rows = CGWindowListCopyWindowInfo(onScreen ? [.optionOnScreenOnly,.excludeDesktopElements] : [.optionAll,.excludeDesktopElements], kCGNullWindowID) as? [[String:Any]] else { return [] }
        return rows.compactMap { row in
            guard (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                  (row[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let number = row[kCGWindowNumber as String] as? NSNumber,
                  let dict = row[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation:dict), bounds.width > 1, bounds.height > 1 else { return nil }
            guard number.uint32Value != 0, bounds.width > 1, bounds.height > 1 else { return nil }
            return Record(key:.init(pid:pid,processStart:start,number:number.uint32Value),bounds:bounds,
                          visible:(row[kCGWindowIsOnscreen as String] as? Bool) == true,
                          name:names ? (row[kCGWindowName as String] as? String ?? "") : "")
        }
    }
    static func frontKey(pid: pid_t) -> WindowKey? { records(pid:pid,onScreen:true).first?.key }

    private static func frame(_ window: AXUIElement) -> CGRect? {
        guard let pos = attribute(window,kAXPositionAttribute), CFGetTypeID(pos) == AXValueGetTypeID(),
              let size = attribute(window,kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, extent = CGSize.zero
        guard AXValueGetValue(pos as! AXValue,.cgPoint,&point),
              AXValueGetValue(size as! AXValue,.cgSize,&extent) else { return nil }
        return CGRect(origin:point,size:extent)
    }

    // Match AX titles to Quartz window numbers by bounds. Never assign ambiguous sibling titles by array index.
    private static func record(_ window: AXUIElement, title: String, in rows: [Record], focused: Bool) -> Record? {
        guard let bounds = frame(window) else { return focused && rows.count == 1 ? rows.first : nil }
        let candidates = rows.filter { abs($0.bounds.minX - bounds.minX) < 2 && abs($0.bounds.minY - bounds.minY) < 2 &&
                                       abs($0.bounds.width - bounds.width) < 2 && abs($0.bounds.height - bounds.height) < 2 }
        if candidates.count == 1 { return candidates[0] }
        let named = candidates.filter { !title.isEmpty && $0.name == title }
        if named.count == 1 { return named[0] }
        return focused ? candidates.first(where:{ $0.visible }) : nil
    }

    static func windows(pid: pid_t, titles: Bool) -> [Choice] {
        let allowed = titles && trusted
        let rows = records(pid:pid,onScreen:false,names:allowed)
        var choices = rows.map { Choice(key:$0.key,title:$0.name) }
        guard allowed, !rows.isEmpty, !Task.isCancelled else { return choices }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.12)
        guard let items = attribute(app,kAXWindowsAttribute) as? [AXUIElement] else { return choices }
        let focused = element(attribute(app,kAXFocusedWindowAttribute)) ?? element(attribute(app,kAXMainWindowAttribute))
        for item in items.prefix(150) {
            if Task.isCancelled { break }
            AXUIElementSetMessagingTimeout(item,0.08)
            let name = attribute(item,kAXTitleAttribute) as? String ?? ""
            guard !name.isEmpty, let row = record(item,title:name,in:rows,focused:false),
                  let idx = choices.firstIndex(where:{ $0.key == row.key }) else { continue }
            choices[idx].title = name
        }
        if let focused {
            let name = attribute(focused,kAXTitleAttribute) as? String ?? ""
            if !name.isEmpty, let row = record(focused,title:name,in:rows,focused:true),
               let i = choices.firstIndex(where:{ $0.key == row.key }) { choices[i].title = name }
        }
        return choices
    }

    static func existing(_ keys: Set<WindowKey>, verifyWithAX: Bool = false) -> Set<WindowKey>? {
        guard !keys.isEmpty,
              let rows = CGWindowListCopyWindowInfo(.optionAll,kCGNullWindowID) as? [[String:Any]] else { return nil }
        let numbers = Set(keys.map(\.number))
        var owners: [UInt32:Int32] = [:]
        var visible = Set<UInt32>()
        for row in rows {
            if let number = (row[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
               numbers.contains(number), let pid = (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value {
                owners[number] = pid
                if (row[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue == true { visible.insert(number) }
            }
        }
        var live = Set(keys.filter { owners[$0.number] == $0.pid && startTime($0.pid) == $0.processStart })
        for (pid, hidden) in Dictionary(grouping:live.filter { !visible.contains($0.number) },by:\.pid) {
            guard let process = NSRunningApplication(processIdentifier:pid), !process.isHidden else { continue }
            if verifyWithAX && trusted {
                let records = records(pid:pid,onScreen:false,names:false)
                let app = AXUIElementCreateApplication(pid)
                AXUIElementSetMessagingTimeout(app,0.12)
                guard let open = attribute(app,kAXWindowsAttribute) as? [AXUIElement] else { continue }
                let bounds = open.compactMap { frame($0) }
                // If an app omits window geometry, its off-screen windows cannot safely be expired by frame.
                guard bounds.count == open.count else { continue }
                for key in hidden {
                    guard let rect = records.first(where:{ $0.key == key })?.bounds else { continue }
                    if !bounds.contains(where:{ abs($0.minX-rect.minX)<2 && abs($0.minY-rect.minY)<2 &&
                                                 abs($0.width-rect.width)<2 && abs($0.height-rect.height)<2 }) {
                        live.remove(key)
                    }
                }
            } else {
                // Quartz may retain the backing number after an AppKit window closes. Without AX,
                // expire a window that leaves the visible window list instead of reapplying its rule later.
                live.subtract(hidden)
            }
        }
        return live
    }

    static func read(pid: pid_t, bundleID: String) -> WindowDetails? {
        guard trusted, !Task.isCancelled else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.09)
        guard let window = element(attribute(app,kAXFocusedWindowAttribute)) ?? element(attribute(app,kAXMainWindowAttribute)) else { return nil }
        AXUIElementSetMessagingTimeout(window, 0.09)
        var title = attribute(window,kAXTitleAttribute) as? String ?? ""
        let onScreen = records(pid:pid,onScreen:true,names:true)
        var key = record(window,title:title,in:onScreen,focused:true)?.key
        if key == nil { key = record(window,title:title,in:records(pid:pid,onScreen:false,names:true),focused:false)?.key }
        if key == nil { key = record(window,title:title,in:records(pid:pid,onScreen:false,names:true),focused:true)?.key }
        var domain: String?
        if browsers.contains(bundleID), !Task.isCancelled {
            if let url = address(attribute(window, kAXDocumentAttribute)), !url.isEmpty {
                domain = WebDomain.host(of: url)
            } else {
                domain = visibleDomain(window: window, app: app)
            }
            guard !Task.isCancelled, let current = element(attribute(app,kAXFocusedWindowAttribute)) ?? element(attribute(app,kAXMainWindowAttribute)),
                  CFEqual(current, window) else { return nil }
            let finalTitle = attribute(window, kAXTitleAttribute) as? String ?? ""
            if title != finalTitle {
                // Navigation happened during the AX requests. Never combine two tabs' metadata.
                title = finalTitle
                domain = nil
            }
        }
        return WindowDetails(title:title,domain:domain,windowID:Int(bitPattern:CFHash(window)),key:key)
    }

    private static let containers: Set<String> = [
        "AXWindow", "AXGroup", "AXTabGroup", "AXSplitGroup", "AXScrollArea",
        "AXLayoutArea", "AXUnknown", "AXBrowser", "AXContainer"
    ]

    private static func children(_ item: AXUIElement) -> [AXUIElement] {
        for name in [kAXVisibleChildrenAttribute, kAXChildrenAttribute] {
            var array: CFArray?
            if AXUIElementCopyAttributeValues(item, name as CFString, 0, 64, &array) == .success,
               let array {
                return (array as NSArray).compactMap { element($0 as CFTypeRef) }
            }
        }
        return []
    }

    // Walk browser chrome only. A top-level web area is a leaf for this reader.
    // If panes are side by side, use the pane containing keyboard focus.
    private static func visibleDomain(window: AXUIElement, app: AXUIElement) -> String? {
        let deadline = ProcessInfo.processInfo.systemUptime + 0.40
        func host(_ area: AXUIElement) -> String? {
            address(attribute(area, kAXURLAttribute)).flatMap(WebDomain.host(of:))
        }
        var focus = element(attribute(app, kAXFocusedUIElementAttribute))
        var focusedAreas: [AXUIElement] = []
        for _ in 0..<32 {
            guard let node = focus, !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { break }
            if CFEqual(node, window) {
                if let outermost = focusedAreas.last { return host(outermost) }
                break
            }
            AXUIElementSetMessagingTimeout(node, 0.06)
            if attribute(node, kAXRoleAttribute) as? String == "AXWebArea" { focusedAreas.append(node) }
            focus = element(attribute(node, kAXParentAttribute))
        }
        var queue = [window]
        var seen = Set<AXUIElement>()
        var areas: [AXUIElement] = []
        var index = 0
        while index < queue.count && index < 96 {
            guard !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return nil }
            let node = queue[index]
            index += 1
            guard seen.insert(node).inserted else { continue }
            AXUIElementSetMessagingTimeout(node, 0.06)
            let role = attribute(node, kAXRoleAttribute) as? String ?? ""
            if role == "AXWebArea" {
                areas.append(node)
            } else if containers.contains(role) {
                queue.append(contentsOf: children(node))
            }
        }
        guard !areas.isEmpty, index == queue.count else { return nil }
        if areas.count == 1 { return host(areas[0]) }
        return focusedAreas.last(where:areas.contains).flatMap(host)
    }
}
