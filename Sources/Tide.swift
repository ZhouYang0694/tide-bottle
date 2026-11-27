import Foundation

enum TideRole: String, Codable, CaseIterable {
    case rising, falling
    var name: String { self == .rising ? localized("Rise") : localized("Ebb") }
}

enum TideSound: String, Codable, CaseIterable {
    case silent, drop, glass
    var name: String {
        switch self {
        case .silent: return localized("Silent")
        case .drop: return localized("Water drop")
        case .glass: return localized("Glass chime")
        }
    }
}

struct TideCrossing: Equatable {
    let mark: Int
    let rising: Bool

    static func last(from old: Double, to new: Double) -> Self? {
        if new > old, let mark = (1...3).last(where: { old < Double($0) && Double($0) <= new }) {
            return Self(mark: mark, rising: true)
        }
        if new < old, let mark = (0...3).first(where: { new <= Double($0) && Double($0) < old }) {
            return Self(mark: mark, rising: false)
        }
        return nil
    }
}

struct TidePulse {
    let crossing: TideCrossing
    let date: Date
    static let duration = 2.1

    static func crossed(from before: WaterMeter, to after: WaterMeter, since start: Date, pace: TideTiming) -> Self? {
        guard let crossing = TideCrossing.last(from:before.height,to:after.height), crossing.mark > 0 else { return nil }
        let offset = crossing.rising
            ? (WaterMeter.marks[crossing.mark] - before.seconds) / pace.riseRate
            : (before.height - Double(crossing.mark)) * WaterMeter.ebbStep / pace.ebbRate
        return Self(crossing:crossing,date:start.addingTimeInterval(max(0,offset)))
    }

    func brightness(at now: Date, reduceMotion: Bool) -> Double {
        let age = now.timeIntervalSince(date)
        guard age >= 0, age < Self.duration else { return 0 }
        if reduceMotion { return 1 }
        let wave = sin(.pi * 3 * age / Self.duration)
        return wave * wave
    }
}

struct TideOverflow {
    static let jumpDuration: TimeInterval = 1.8
    static let jumpPeriod: TimeInterval = 2.25
    let began: Date
    private let firstJump: Date

    init(began: Date, after pulse: TidePulse? = nil, finishingJump: Date? = nil) {
        self.began = began
        var next = began
        if let pulse, pulse.crossing == TideCrossing(mark:3,rising:true) {
            next = max(next,pulse.date.addingTimeInterval(Self.jumpPeriod))
        }
        if let finishingJump { next = max(next,finishingJump.addingTimeInterval(Self.jumpPeriod)) }
        firstJump = next
    }

    func airborneSince(at now: Date) -> Date? {
        let age = now.timeIntervalSince(firstJump)
        guard age >= 0 else { return nil }
        let cycle = age.truncatingRemainder(dividingBy:Self.jumpPeriod)
        return cycle < Self.jumpDuration ? now.addingTimeInterval(-cycle) : nil
    }

    static func jumpFraction(at now: Date, pulse: TidePulse?, overflow: Self?, finishingJump: Date? = nil) -> Double? {
        let third = pulse?.crossing == TideCrossing(mark:3,rising:true) ? pulse?.date : nil
        for takeoff in [third,finishingJump,overflow?.airborneSince(at:now)].compactMap({ $0 }) {
            let age = now.timeIntervalSince(takeoff)
            if (0..<jumpDuration).contains(age) { return age / jumpDuration }
        }
        return nil
    }
}

// A falling tide stops new splashes. The last jump and droplets already in the air can land.
struct TideRetreat {
    let overflow: TideOverflow
    let began: Date
    let finishingJump: Date?

    init(from overflow: TideOverflow, at date: Date, carrying jump: Date? = nil) {
        self.overflow = overflow
        began = date
        finishingJump = overflow.airborneSince(at:date) ?? jump
    }
}

struct TideFrame {
    var height: Double
    var pulse: TidePulse?
    var overflow: TideOverflow?
    var retreat: TideRetreat?
    var finishingJump: Date? { retreat?.finishingJump }
}

struct TideApp: Codable, Equatable, Identifiable {
    let id: String
    let name: String

    var displayName: String {
        switch (id, name) {
        case ("com.apple.Chess", "国际象棋"), ("com.apple.Chess", "Chess"): return localized("Chess")
        case ("com.apple.Notes", "备忘录"), ("com.apple.Notes", "Notes"): return localized("Notes")
        case ("com.apple.TextEdit", "文本编辑"), ("com.apple.TextEdit", "TextEdit"): return localized("TextEdit")
        case ("com.apple.Terminal", "终端"), ("com.apple.Terminal", "Terminal"): return localized("Terminal")
        default: return name
        }
    }
}

extension TideApp {
    init?(bundleURL: URL) {
        guard bundleURL.pathExtension.lowercased() == "app", let bundle = Bundle(url:bundleURL),
              let id = bundle.bundleIdentifier, !id.isEmpty, id != Bundle.main.bundleIdentifier else { return nil }
        let display = FileManager.default.displayName(atPath:bundleURL.path)
        self.init(id:id,name:display.hasSuffix(".app") ? String(display.dropLast(4)) : display)
    }
}

struct AppRule: Codable, Equatable, Identifiable {
    var app: TideApp
    var role: TideRole
    var id: String { app.id }
}

struct WaterMeter: Codable, Equatable {
    static let marks: [TimeInterval] = [0, 120, 300, 480]
    static let ebbStep: TimeInterval = 120
    static let brimSeconds = marks[3] + marks[1]
    static let brimHeight = Double(marks.count)
    private static let stops = marks + [brimSeconds]
    private(set) var seconds: TimeInterval = 0

    var atBrim: Bool { seconds >= Self.brimSeconds }
    func timeToBrim(at pace: TideTiming) -> TimeInterval { max(0,Self.brimSeconds-seconds) / pace.riseRate }
    var level: Int { Self.marks.lastIndex(where: { seconds >= $0 }) ?? 0 }
    var height: Double {
        if atBrim { return Self.brimHeight }
        let index = level
        return Double(index) + (seconds - Self.stops[index]) / (Self.stops[index + 1] - Self.stops[index])
    }

    mutating func rise(_ amount: TimeInterval) {
        seconds = min(Self.brimSeconds, seconds + amount)
    }

    mutating func ebb(_ amount: TimeInterval) {
        guard seconds > 0 else { return }
        var target = max(0, height - amount / Self.ebbStep)
        if abs(target - target.rounded()) < 0.000000001 { target = target.rounded() }
        guard target < Self.brimHeight else { return }
        let base = Int(target)
        seconds = Self.stops[base] + (target - Double(base)) * (Self.stops[base + 1] - Self.stops[base])
    }
}

struct Visit: Codable, Equatable {
    let app: TideApp
    let before: WaterMeter
    var seconds: TimeInterval = 0
    var subsequentWork: TimeInterval = 0
    var correctionEbb: TimeInterval?
}

struct WorkProfile: Identifiable, Codable, Equatable {
    enum NameKind: String, Codable { case daily, writing, development, custom }
    let id: UUID
    var name: String
    var nameKind: NameKind?
    var rules: [WindowRule]
    var otherTide: OtherTide

    init(name: String, nameKind: NameKind = .custom, rules: [WindowRule] = [], otherTide: OtherTide = .hold) {
        id = UUID()
        self.name = name
        self.nameKind = nameKind
        self.rules = rules
        self.otherTide = otherTide
    }

    var displayName: String {
        switch nameKind {
        case .daily: return localized("Everyday work")
        case .writing: return localized("Writing")
        case .development: return localized("Development")
        default: return name
        }
    }

    // Old archives have no marker. Recognize the factory profiles by their
    // original name and app rules. Preserve ambiguous or user-entered names.
    mutating func recognizeLegacyName() {
        guard nameKind == nil else { return }
        let apps = Set(rules.filter { $0.field == .application }.compactMap { $0.app?.id })
        switch name {
        case "日常工作" where apps.isSuperset(of:["com.apple.Notes","com.apple.TV","com.apple.Chess","com.apple.TextEdit"]): nameKind = .daily
        case "写作" where apps.contains("com.apple.iWork.Pages"): nameKind = .writing
        case "开发" where apps.contains("com.apple.dt.Xcode"): nameKind = .development
        default: nameKind = .custom
        }
    }

    static var suggestions: [WorkProfile] {
        func app(_ id: String, _ name: String, _ action: WindowAction) -> WindowRule {
            WindowRule(field:.application,app:TideApp(id:id,name:name),action:action)!
        }
        return [
            WorkProfile(name:"写作",nameKind:.writing,rules:[app("com.apple.iWork.Pages","Pages",.allowlist),
                app("com.apple.Notes","备忘录",.allowlist),app("com.apple.TextEdit","文本编辑",.allowlist),
                app("com.apple.TV","Apple TV",.blocklist)]),
            WorkProfile(name:"开发",nameKind:.development,rules:[app("com.apple.dt.Xcode","Xcode",.allowlist),
                app("com.microsoft.VSCode","Visual Studio Code",.allowlist),app("com.apple.Terminal","终端",.allowlist),
                app("com.apple.Chess","国际象棋",.blocklist)])
        ]
    }
}

struct TideArchive: Codable, Equatable {
    var meter = WaterMeter()
    var recent: Visit?
    var breakUntil: Date?
    var sound: TideSound = .silent
    var timing: TideTiming?
    var pace: TideTiming { timing ?? TideTiming() }
    fileprivate(set) var profiles: [WorkProfile]
    fileprivate(set) var activeProfileID: UUID
    fileprivate(set) var isLeisure = false
    private var activeIndex: Int { profiles.firstIndex { $0.id == activeProfileID } ?? 0 }
    var activeProfile: WorkProfile { profiles[activeIndex] }
    var windowRules: [WindowRule] {
        get { profiles[activeIndex].rules }
        set { profiles[activeIndex].rules = newValue }
    }
    var otherTide: OtherTide {
        get { profiles[activeIndex].otherTide }
        set { profiles[activeIndex].otherTide = newValue }
    }

    init() {
        let first = WorkProfile(name:"日常工作",nameKind:.daily)
        profiles = [first]
        activeProfileID = first.id
    }

    func canNameProfile(_ input: String, except id: UUID? = nil) -> Bool {
        let name = input.trimmingCharacters(in:.whitespacesAndNewlines)
        return !name.isEmpty && !profiles.contains { $0.id != id && ($0.name.localizedCaseInsensitiveCompare(name) == .orderedSame || $0.displayName.localizedCaseInsensitiveCompare(name) == .orderedSame) }
    }

    private enum CodingKeys: String, CodingKey {
        case rules, meter, recent, breakUntil, sound, timing, windowRules, otherTide, profiles, activeProfileID, isLeisure
    }
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy:CodingKeys.self)
        meter = try c.decode(WaterMeter.self, forKey:.meter)
        recent = try c.decodeIfPresent(Visit.self, forKey:.recent)
        breakUntil = try c.decodeIfPresent(Date.self, forKey:.breakUntil)
        sound = try c.decode(TideSound.self, forKey:.sound)
        timing = try c.decodeIfPresent(TideTiming.self, forKey:.timing)
        if let saved = try c.decodeIfPresent([WorkProfile].self,forKey:.profiles), let first = saved.first {
            profiles = saved
            for index in profiles.indices { profiles[index].recognizeLegacyName() }
            let selected = try c.decodeIfPresent(UUID.self,forKey:.activeProfileID)
            activeProfileID = saved.first(where:{ $0.id == selected })?.id ?? first.id
            isLeisure = try c.decodeIfPresent(Bool.self,forKey:.isLeisure) ?? false
            return
        }
        otherTide = try c.decodeIfPresent(OtherTide.self, forKey:.otherTide) ?? .hold
        let oldApps = try c.decodeIfPresent([AppRule].self, forKey:.rules) ?? []
        let explicit = try c.decodeIfPresent([WindowRule].self, forKey:.windowRules) ?? []
        // An explicit whole-app selection supersedes its older app-list entry.
        for item in oldApps {
            if let rule = WindowRule(field:.application, app:item.app, action:WindowAction(tide:item.role)) { insert(rule) }
        }
        for rule in explicit { insert(rule) }
        profiles += WorkProfile.suggestions
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy:CodingKeys.self)
        try c.encode(meter, forKey:.meter)
        try c.encodeIfPresent(recent, forKey:.recent)
        try c.encodeIfPresent(breakUntil, forKey:.breakUntil)
        try c.encode(sound, forKey:.sound)
        try c.encodeIfPresent(timing, forKey:.timing)
        try c.encode(profiles, forKey:.profiles)
        try c.encode(activeProfileID, forKey:.activeProfileID)
        try c.encode(isLeisure, forKey:.isLeisure)
    }
    mutating func insert(_ rule: WindowRule) {
        windowRules.removeAll { $0.id == rule.id || $0.sameCondition(as:rule) }
        windowRules.append(rule)
    }
    func wholeAppRule(for app: TideApp) -> WindowRule? {
        windowRules.last { $0.field == .application && $0.app?.id == app.id }
    }
    static var starter: Self {
        var result = Self()
        for (id,name,action): (String,String,WindowAction) in [
            ("com.apple.TV","Apple TV",.blocklist), ("com.apple.Chess","国际象棋",.blocklist),
            ("com.apple.Notes","备忘录",.allowlist), ("com.apple.TextEdit","文本编辑",.allowlist)
        ] {
            result.insert(WindowRule(field:.application, app:.init(id:id,name:name), action:action)!)
        }
        result.profiles += WorkProfile.suggestions
        return result
    }
}

// Only the most recent rising visit needs a snapshot. Work after that visit
// can be replayed against it when the user corrects a classification.
struct TideSession {
    private(set) var archive: TideArchive
    private(set) var focusContext: TideFocus?
    private(set) var lastExternal: TideFocus?
    private var workOverride: TideFocus?
    private var baseDecision = TideDecision.otherwise(.hold)
    private var sameVisit = false

    init(archive: TideArchive = TideArchive()) { self.archive = archive }

    var front: TideApp? { focusContext?.app }
    var role: TideRole? {
        guard !archive.isLeisure, focusContext != nil else { return nil }
        if let workOverride, focusContext == workOverride { return .falling }
        return baseDecision.role
    }

    func decision(for context: TideFocus) -> TideDecision {
        if workOverride == context { return .corrected }
        return TideDecision.resolve(context, in: archive)
    }

    mutating func focus(_ app: TideApp?, window: WindowDetails? = nil) {
        guard !archive.isLeisure else { return }
        let next = app.map { app in
            TideFocus(app: app, window: archive.wholeAppRule(for:app) == nil ? window : nil)
        }
        guard focusContext != next else { return }
        if let next {
            if next != lastExternal { sameVisit = false; workOverride = nil }
            lastExternal = next
        }
        focusContext = next
        baseDecision = next.map { TideDecision.resolve($0, in: archive) } ?? .otherwise(archive.otherTide)
    }

    mutating func forgetWindow() {
        let active = front, previous = lastExternal?.app
        if focusContext?.window != nil || lastExternal?.window != nil {
            workOverride = nil
            sameVisit = false
            lastExternal = previous.map { TideFocus(app: $0, window: nil) }
            focusContext = nil
            focus(active)
        }
    }

    private mutating func rulesChanged(previous: TideDecision?) {
        if let last = lastExternal, last.window != nil, archive.wholeAppRule(for:last.app) != nil {
            forgetWindow()
        }
        if let latest = lastExternal, previous != TideDecision.resolve(latest, in: archive) {
            sameVisit = false
            workOverride = nil
        }
        baseDecision = focusContext.map { TideDecision.resolve($0, in: archive) } ?? .otherwise(archive.otherTide)
    }

    private mutating func clearVisit() {
        focusContext = nil
        lastExternal = nil
        workOverride = nil
        sameVisit = false
        baseDecision = .otherwise(.hold)
    }

    @discardableResult mutating func activateProfile(_ id: UUID) -> Bool {
        guard (archive.activeProfileID != id || archive.isLeisure), archive.profiles.contains(where:{ $0.id == id }) else { return false }
        let previous = focusContext
        if id != archive.activeProfileID { archive.recent = nil }
        archive.activeProfileID = id
        archive.isLeisure = false
        clearVisit()
        focus(previous?.app,window:previous?.window)
        return true
    }

    mutating func enterLeisure() {
        guard !archive.isLeisure else { return }
        archive.isLeisure = true
        archive.breakUntil = nil
        clearVisit()
    }

    @discardableResult mutating func addProfile(_ name: String, copyCurrent: Bool) -> Bool {
        guard archive.canNameProfile(name) else { return false }
        let profile = WorkProfile(name:name.trimmingCharacters(in:.whitespacesAndNewlines),
                                  rules:copyCurrent ? archive.windowRules : [], otherTide:copyCurrent ? archive.otherTide : .hold)
        archive.profiles.append(profile)
        return activateProfile(profile.id)
    }

    @discardableResult mutating func renameProfile(_ id: UUID, to name: String) -> Bool {
        guard archive.canNameProfile(name,except:id), let i = archive.profiles.firstIndex(where:{ $0.id == id }) else { return false }
        let trimmed = name.trimmingCharacters(in:.whitespacesAndNewlines)
        if archive.profiles[i].displayName != trimmed {
            archive.profiles[i].name = trimmed
            archive.profiles[i].nameKind = .custom
        }
        return true
    }

    @discardableResult mutating func deleteProfile(_ id: UUID) -> Bool {
        guard archive.profiles.contains(where:{ $0.id == id }), let replacement = archive.profiles.first(where:{ $0.id != id }) else { return false }
        if id == archive.activeProfileID { activateProfile(replacement.id) }
        archive.profiles.removeAll { $0.id == id }
        return true
    }

    mutating func expireWindows(_ keys: Set<WindowKey>) {
        let previous = lastExternal.map { TideDecision.resolve($0,in:archive) }
        for i in archive.profiles.indices {
            archive.profiles[i].rules.removeAll { rule in rule.windowKey.map(keys.contains) ?? false }
        }
        rulesChanged(previous:previous)
    }

    // Every entry point, including edits, verifies the current membership before moving a target.
    mutating func saveWindowRule(_ rule: WindowRule, confirming confirmed: [WindowRule] = []) -> RuleSaveResult {
        let moves = archive.windowRules.filter {
            ($0.id == rule.id || $0.sameCondition(as:rule)) && $0.action != rule.action
        }
        if moves.contains(where:{ !confirmed.contains($0) }) { return .confirmMove(moves) }
        if archive.windowRules.contains(where:{ $0.sameCondition(as:rule) && $0.action == rule.action }),
           !archive.windowRules.contains(where:{ $0.id == rule.id && $0 != rule }) { return .saved }
        let previous = lastExternal.map { TideDecision.resolve($0, in:archive) }
        archive.insert(rule)
        rulesChanged(previous:previous)
        return .saved
    }
    mutating func removeWindowRule(_ id: UUID) {
        removeWindowRules { $0.id == id }
    }
    mutating func removeWindowRules(where matches: (WindowRule) -> Bool) {
        guard archive.windowRules.contains(where:matches) else { return }
        let previous = lastExternal.map { TideDecision.resolve($0, in:archive) }
        archive.windowRules.removeAll(where:matches)
        rulesChanged(previous:previous)
    }
    mutating func setOtherTide(_ other: OtherTide) {
        guard other != archive.otherTide else { return }
        let previous = lastExternal.map { TideDecision.resolve($0, in:archive) }
        archive.otherTide = other
        rulesChanged(previous:previous)
    }

    mutating func beginBreak(at now: Date) {
        archive.breakUntil = now.addingTimeInterval(300)
        sameVisit = false
    }

    mutating func endBreak() { archive.breakUntil = nil }
    mutating func setSound(_ sound: TideSound) { archive.sound = sound }
    mutating func setTiming(_ timing: TideTiming) { archive.timing = timing }

    mutating func advance(by elapsed: TimeInterval, ending now: Date, enabled: Bool = true) {
        guard !archive.isLeisure else { return }
        var dt = max(0, elapsed)
        if let end = archive.breakUntil {
            guard now >= end else { return }
            archive.breakUntil = nil
            dt = min(dt, now.timeIntervalSince(end))
        }
        guard enabled, dt.isFinite, dt > 0, let app = front else { return }
        switch role {
        case .rising:
            if !sameVisit || archive.recent?.app.id != app.id {
                archive.recent = Visit(app: app, before: archive.meter)
            }
            sameVisit = true
            if var visit = archive.recent {
                visit.correctionEbb = min(WaterMeter.brimHeight * WaterMeter.ebbStep, (visit.correctionEbb ?? visit.seconds) + dt * archive.pace.ebbRate)
                visit.seconds += dt
                archive.recent = visit
            }
            archive.meter.rise(dt * archive.pace.riseRate)
        case .falling:
            let ebb = dt * archive.pace.ebbRate
            archive.meter.ebb(ebb)
            if var visit = archive.recent {
                visit.subsequentWork = min(WaterMeter.brimHeight * WaterMeter.ebbStep, visit.subsequentWork + ebb)
                archive.recent = visit
            }
        case nil:
            break
        }
    }

    @discardableResult mutating func markRecentAsWork() -> Bool {
        guard !archive.isLeisure, let visit = archive.recent else { return false }
        var restored = visit.before
        restored.ebb((visit.correctionEbb ?? visit.seconds) + visit.subsequentWork)
        archive.meter = restored
        archive.recent = nil
        if sameVisit && lastExternal?.app.id == visit.app.id { workOverride = lastExternal }
        sameVisit = false
        return true
    }
}

struct DemoTide {
    private static let rate = 40.0
    static let brimAt = WaterMeter.brimSeconds / rate
    static let ebbAt = brimAt + 7
    static let duration = ebbAt + WaterMeter.brimHeight * WaterMeter.ebbStep / rate + 1
    static let events: [(TimeInterval, TideCrossing)] = {
        let marks = 1..<WaterMeter.marks.count
        let up = marks.map { (WaterMeter.marks[$0] / rate, TideCrossing(mark:$0,rising:true)) }
        let down = marks.reversed().map { mark in
            (ebbAt + (WaterMeter.brimHeight-Double(mark)) * WaterMeter.ebbStep / rate, TideCrossing(mark:mark,rising:false))
        }
        return up + down
    }()
    let height: Double
    let pulse: TidePulse?
    let overflow: TideOverflow?
    let retreat: TideRetreat?
    var finishingJump: Date? { retreat?.finishingJump }
    init(start: Date, now: Date) {
        let elapsed = max(0, now.timeIntervalSince(start))
        var meter = WaterMeter()
        meter.rise(elapsed * Self.rate)
        if elapsed > Self.ebbAt { meter.ebb((elapsed - Self.ebbAt) * Self.rate) }
        height = meter.height
        pulse = Self.events.last(where: { $0.0 <= elapsed }).map {
            TidePulse(crossing: $0.1, date: start.addingTimeInterval($0.0))
        }
        let spill = TideOverflow(began:start.addingTimeInterval(Self.brimAt))
        overflow = meter.atBrim ? spill : nil
        let leftBrim = start.addingTimeInterval(Self.ebbAt)
        retreat = elapsed > Self.ebbAt && elapsed < Self.ebbAt + TideOverflow.jumpDuration ? TideRetreat(from:spill,at:leftBrim) : nil
    }
}

func clockText(_ seconds: TimeInterval, roundUp: Bool = false) -> String {
    let value = Int(max(0, roundUp ? ceil(seconds) : floor(seconds)))
    if value >= 3600 { return String(format: "%d:%02d:%02d", value / 3600, value / 60 % 60, value % 60) }
    return String(format: "%02d:%02d", value / 60, value % 60)
}
