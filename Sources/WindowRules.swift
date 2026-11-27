import Foundation

// Only the most recent focus is kept in memory. Persisted rules contain the user's own patterns.
struct WindowKey: Codable, Hashable {
    let pid: Int32
    let processStart: UInt64
    let number: UInt32
}

struct WindowDetails: Equatable {
    var title: String
    var domain: String?
    var windowID: Int
    var key: WindowKey?

    init(title: String = "", domain: String? = nil, windowID: Int = 0, key: WindowKey? = nil) {
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.domain = domain
        self.key = key
        self.windowID = key.map { Int($0.number) } ?? windowID
    }
}
struct TideFocus: Equatable {
    let app: TideApp
    let window: WindowDetails?
}

enum WindowRuleField: String, Codable, CaseIterable {
    case application, window, title, domain
    var specificity: Int {
        switch self { case .application: return 3; case .window: return 2; case .title: return 1; case .domain: return 0 }
    }
    var name: String {
        switch self { case .application: return localized("Whole app"); case .window: return localized("This window"); case .title: return localized("Title contains"); case .domain: return localized("Website domain") }
    }
}
enum WindowAction: String, Codable, CaseIterable {
    case allowlist, blocklist, hold
    var role: TideRole? {
        switch self { case .allowlist: return .falling; case .blocklist: return .rising; case .hold: return nil }
    }
    init(tide: TideRole) { self = tide == .rising ? .blocklist : .allowlist }
    var name: String {
        switch self { case .allowlist: return localized("Allowlist"); case .blocklist: return localized("Blocklist"); case .hold: return localized("Always hold") }
    }
    var label: String {
        role.map { localized("%@ (%@)", name, $0.name) } ?? name
    }
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "allowlist": self = .allowlist
        case "blocklist": self = .blocklist
        case "rise": self.init(tide:.rising)
        case "ebb": self.init(tide:.falling)
        case "hold": self = .hold
        default: throw DecodingError.dataCorrupted(.init(codingPath:decoder.codingPath,debugDescription:localized("Unknown rule action")))
        }
    }
}
enum OtherTide: String, Codable, CaseIterable {
    case hold, rise, ebb
    var name: String {
        switch self { case .hold: return localized("Hold steady"); case .rise: return localized("Rise"); case .ebb: return localized("Ebb") }
    }
    var role: TideRole? {
        switch self { case .hold: return nil; case .rise: return .rising; case .ebb: return .falling }
    }
}
enum WebDomain {
    // Accept only web addresses for a live window. A rule may also be a pasted URL or a bare host.
    static func host(of address: String) -> String? {
        guard let url = URL(string: address),
              ["http","https"].contains(url.scheme?.lowercased() ?? ""),
              let raw = url.host?.lowercased() else { return nil }
        var host = raw
        if host.hasSuffix(".") { host.removeLast() }
        guard !host.isEmpty, host.utf8.count <= 253 else { return nil }
        if host.hasPrefix("["), host.hasSuffix("]") { return host }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.allSatisfy({ label in
            !label.isEmpty && label.utf8.count <= 63 && label.first != "-" && label.last != "-" &&
                label.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
        }) else { return nil }
        return host
    }
    static func pattern(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        let address = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: address), url.user == nil, url.password == nil,
              let name = host(of: address), name == "localhost" || name.contains(".") || name.hasPrefix("[") else { return nil }
        return name
    }
}

struct WindowRule: Identifiable, Codable, Equatable {
    let id: UUID
    let field: WindowRuleField
    let value: String
    let app: TideApp?
    let action: WindowAction
    let windowKey: WindowKey?

    init?(id: UUID = UUID(), field: WindowRuleField, value: String = "", app: TideApp? = nil,
          action: WindowAction, windowKey: WindowKey? = nil) {
        let input = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let scope: WindowRuleField = field == .title && input.isEmpty ? .application : field
        switch scope {
        case .application, .window:
            guard let app, !app.id.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
            if scope == .window && (windowKey?.number ?? 0) == 0 { return nil }
            self.value = ""
        case .title: self.value = input
        case .domain:
            guard let host = WebDomain.pattern(input) else { return nil }
            self.value = host
        }
        self.id = id
        self.field = scope
        self.app = scope == .domain ? nil : app
        self.windowKey = scope == .window ? windowKey : nil
        self.action = action
    }
    var label: String {
        switch field {
        case .application: return localized("%@ · all windows", app?.displayName ?? localized("App"))
        case .window: return localized("%1$@ · window #%2$@", app?.displayName ?? localized("App"), String(windowKey?.number ?? 0))
        case .domain: return value
        case .title: return (app.map { $0.displayName + " · " } ?? "") + localized("Title contains “%@”", value)
        }
    }
    func sameCondition(as other: Self) -> Bool {
        field == other.field && app?.id == other.app?.id && windowKey == other.windowKey &&
            value.compare(other.value, options: [.caseInsensitive,.diacriticInsensitive,.widthInsensitive]) == .orderedSame
    }
    func matches(_ focus: TideFocus) -> Bool {
        switch field {
        case .application: return app?.id == focus.app.id
        case .window: return app?.id == focus.app.id && windowKey != nil && windowKey == focus.window?.key
        case .title:
            guard let window = focus.window, app == nil || app?.id == focus.app.id else { return false }
            return window.title.range(of:value, options:[.caseInsensitive,.diacriticInsensitive,.widthInsensitive]) != nil
        case .domain:
            guard let host = focus.window?.domain else { return false }
            return host == value || host.hasSuffix("." + value)
        }
    }
    func outranks(_ other: Self) -> Bool {
        if field != other.field { return field.specificity > other.field.specificity }
        if (app == nil) != (other.app == nil) { return app != nil }
        return value.count >= other.value.count
    }
    static let examples = [
        WindowRule(field:.domain, value:"bilibili.com", action:.blocklist)!,
        WindowRule(field:.domain, value:"developer.apple.com", action:.allowlist)!,
        WindowRule(field:.title, value:localized("Swift tutorial"), action:.allowlist)!
    ]
}

enum RuleSaveResult: Equatable {
    case saved, windowClosed, confirmMove([WindowRule])
}

enum TideDecision: Equatable {
    case window(WindowRule), otherwise(OtherTide), corrected
    var role: TideRole? {
        switch self {
        case .window(let rule): return rule.action.role
        case .otherwise(let action): return action.role
        case .corrected: return .falling
        }
    }
    var label: String {
        switch self {
        case .window(let rule): return rule.action.label + " · " + rule.label
        case .otherwise(let action): return localized("%@ · unlisted", action.name)
        case .corrected: return localized("Ebb · counted as work")
        }
    }
    static func resolve(_ focus: TideFocus, in archive: TideArchive) -> Self {
        var best: WindowRule?
        for rule in archive.windowRules where rule.matches(focus) {
            if let incumbent = best, !rule.outranks(incumbent) { continue }
            best = rule
        }
        return best.map { .window($0) } ?? .otherwise(archive.otherTide)
    }
}
