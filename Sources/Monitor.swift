import AppKit
import Combine

@MainActor
final class TideMonitor: ObservableObject {
    private(set) var session: TideSession
    private(set) var now = Date()
    private(set) var corrected = false
    private(set) var previewStart: Date?
    private(set) var leisureStart: Date?
    private(set) var modeRevision = 0
    private(set) var windowRecognition: Bool
    private(set) var windowPermission = false
    private var activePID: pid_t?
    private var recentProcess: NSRunningApplication?
    private var recentKey: WindowKey?
    private var lastWindowSweep: TimeInterval = 0
    private var scanGeneration = 0
    private var scan: Task<Void, Never>?
    private let checkWindowTrust: () -> Bool
    private let readWindow: @Sendable (pid_t, String) -> WindowDetails?
    private var previewSoundIndex: Int?
    private var blocks: Set<String> = []
    private var lastUptime = ProcessInfo.processInfo.systemUptime
    private var lastWrite = ProcessInfo.processInfo.systemUptime
    private var written: TideArchive
    private let defaults: UserDefaults
    private let key = "tide.archive.v1"
    private var timer: Timer?
    private let audio = TideAudio()
    private(set) var pulse: TidePulse?
    private var overflow: TideOverflow?
    private var retreat: TideRetreat?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    var indicatorChanged: (() -> Void)?
    var suspensionChanged: (() -> Void)?

    init(defaults: UserDefaults = .standard,
         checkWindowTrust: @escaping () -> Bool = { WindowReader.trusted },
         readWindow: @escaping @Sendable (pid_t, String) -> WindowDetails? = { WindowReader.read(pid: $0, bundleID: $1) }) {
        self.defaults = defaults
        self.checkWindowTrust = checkWindowTrust
        self.readWindow = readWindow
        windowRecognition = defaults.bool(forKey: "tide.recognizeWindows.v1")
        let bytes = defaults.data(forKey:key)
        let decoded = bytes.flatMap { try? JSONDecoder().decode(TideArchive.self,from:$0) }
        let archive = decoded ?? .starter
        written = archive
        session = TideSession(archive:archive)
        leisureStart = archive.isLeisure ? Date() : nil
        if archive.meter.atBrim && !archive.isLeisure && archive.breakUntil == nil {
            overflow = TideOverflow(began:now)
        }
        let stored = bytes.flatMap { try? JSONSerialization.jsonObject(with:$0) as? [String:Any] }
        let timingChanged = (stored?["timing"] as? NSDictionary).map {
            !$0.isEqual(to:["fullSeconds":archive.pace.fullSeconds,"ebbSeconds":archive.pace.ebbSeconds])
        } ?? false
        let needsMigration = decoded != nil && (stored?["profiles"] == nil || timingChanged)
        if bytes == nil || needsMigration, let data = try? JSONEncoder().encode(archive) {
            defaults.set(data,forKey:key)
        }
    }

    var archive: TideArchive { session.archive }
    var front: TideApp? { session.front }
    var suspended: Bool { !blocks.isEmpty }
    var restRemaining: TimeInterval { max(0, archive.breakUntil?.timeIntervalSince(now) ?? 0) }

    static func identify(_ app: NSRunningApplication?) -> TideApp? {
        guard let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return nil }
        return TideApp(id: id, name: app.localizedName ?? id)
    }

    func availableApps() -> [TideApp] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { Self.identify($0) }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    // Take a snapshot before the settings window activates. The window service can still
    // identify the previous app when the user has already clicked the bottle.
    func rememberFrontWindow() {
        guard !archive.isLeisure, !suspended, let running = NSWorkspace.shared.frontmostApplication, Self.identify(running) != nil else { return }
        recentProcess = running
        recentKey = WindowReader.frontKey(pid:running.processIdentifier)
    }

    struct CaptureSource {
        let process: NSRunningApplication
        let app: TideApp
        let key: WindowKey?
    }

    func captureSource() -> CaptureSource? {
        rememberFrontWindow()
        guard !archive.isLeisure, !suspended, let process = recentProcess, !process.isTerminated,
              let app = Self.identify(process) else { return nil }
        let key = WindowReader.frontKey(pid:process.processIdentifier) ?? (recentKey?.pid == process.processIdentifier ? recentKey : nil)
        return CaptureSource(process:process,app:app,key:key)
    }

    func captureTarget(_ source: CaptureSource) async -> TideFocus? {
        let process = source.process, app = source.app, expected = source.key
        guard !archive.isLeisure, !suspended, !process.isTerminated else { return nil }
        let revision = modeRevision
        let pid = process.processIdentifier
        let permitted = windowRecognition && checkWindowTrust()
        let reader = readWindow
        var detail: WindowDetails?
        if permitted {
            detail = await Task.detached(priority:.userInitiated) {
                var result = reader(pid,app.id)
                if let expected, result?.key != expected || result?.title.isEmpty != false {
                    let choice = WindowReader.windows(pid:pid,titles:true).first { $0.key == expected }
                    if result?.key != expected { result = WindowDetails(key:expected) }
                    if let title = choice?.title, !title.isEmpty { result?.title = title }
                }
                return result
            }.value
        }
        guard revision == modeRevision, !archive.isLeisure, !suspended, !process.isTerminated, !Task.isCancelled else { return nil }
        if !windowRecognition || !checkWindowTrust() { detail = nil }
        if let expected {
            guard WindowReader.existing([expected],verifyWithAX:permitted)?.contains(expected) == true else {
                return TideFocus(app:app,window:nil)
            }
            if detail?.key != expected { detail = WindowDetails(key:expected) }
        }
        return TideFocus(app:app,window:detail)
    }

    func windowChoices(for app: TideApp) async -> [WindowReader.Choice] {
        guard !archive.isLeisure else { return [] }
        let revision = modeRevision
        let pids = NSRunningApplication.runningApplications(withBundleIdentifier:app.id)
            .filter { !$0.isTerminated }.map(\.processIdentifier)
        let titles = windowRecognition && checkWindowTrust()
        let result = await Task.detached(priority:.userInitiated) {
            pids.flatMap { WindowReader.windows(pid:$0,titles:titles) }
        }.value
        guard revision == modeRevision, !archive.isLeisure else { return [] }
        let live = WindowReader.existing(Set(result.map(\.key)),verifyWithAX:titles && windowRecognition && checkWindowTrust())
        let choices = result.filter { live?.contains($0.key) ?? true }
        if titles && (!windowRecognition || !checkWindowTrust()) { return choices.map { .init(key:$0.key,title:"") } }
        return choices
    }

    func containsWindow(_ key: WindowKey) -> Bool {
        !archive.isLeisure && WindowReader.existing([key],verifyWithAX:windowRecognition && checkWindowTrust())?.contains(key) == true
    }

    private func expireClosedWindows() {
        let now = ProcessInfo.processInfo.systemUptime
        let keys = Set(archive.profiles.flatMap { $0.rules.compactMap(\.windowKey) })
        guard !keys.isEmpty, now-lastWindowSweep >= 2 else { return }
        lastWindowSweep = now
        guard let live = WindowReader.existing(keys,verifyWithAX:windowRecognition && checkWindowTrust()), live != keys else { return }
        session.expireWindows(keys.subtracting(live))
        persist()
    }

    func start() {
        guard timer == nil else { return }
        followFront()
        lastUptime = ProcessInfo.processInfo.systemUptime
        let ws = NSWorkspace.shared.notificationCenter
        observe(ws, NSWorkspace.didActivateApplicationNotification) { monitor, note in
            guard !monitor.archive.isLeisure, !monitor.suspended else { return }
            monitor.refresh()
            monitor.follow(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
            monitor.publish()
        }
        let events: [(Notification.Name, String, Bool)] = [
            (NSWorkspace.willSleepNotification, "system", true), (NSWorkspace.didWakeNotification, "system", false),
            (NSWorkspace.screensDidSleepNotification, "display", true), (NSWorkspace.screensDidWakeNotification, "display", false),
            (NSWorkspace.sessionDidResignActiveNotification, "session", true), (NSWorkspace.sessionDidBecomeActiveNotification, "session", false)
        ]
        for (name, reason, block) in events {
            observe(ws, name) { monitor, _ in monitor.setBlocked(reason, block) }
        }
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { m, _ in m.setBlocked("lock", true) }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { m, _ in m.setBlocked("lock", false) }
        let clock = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        clock.tolerance = 0.15
        timer = clock
        RunLoop.main.add(clock, forMode: .common)
        tick()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name,
                         action: @escaping @MainActor (TideMonitor, Notification) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated { if let self { action(self, note) } }
        }
        observers.append((center, token))
    }

    private func setBlocked(_ reason: String, _ block: Bool) {
        let wasSuspended = suspended
        refresh()
        if block {
            blocks.insert(reason)
            previewStart = nil
            pulse = nil
            overflow = nil
            retreat = nil
            clearWindowReading()
        }
        else { blocks.remove(reason) }
        if wasSuspended != suspended { suspensionChanged?() }
        followFront()
        persist()
        publish()
    }

    private func refresh() {
        let uptime = ProcessInfo.processInfo.systemUptime
        let date = Date()
        let before = archive.meter
        let elapsed = max(0,uptime - lastUptime)
        let active = archive.breakUntil.map { min(elapsed,max(0,date.timeIntervalSince($0))) } ?? elapsed
        let start = date.addingTimeInterval(-active)
        session.advance(by: elapsed, ending: date, enabled: !suspended && previewStart == nil)
        now = date
        lastUptime = uptime
        if archive.recent != nil { corrected = false }
        if let crossed = TidePulse.crossed(from:before,to:archive.meter,since:start,pace:archive.pace) {
            pulse = crossed
            audio.play(archive.sound, rising: crossed.crossing.rising)
        }
        if archive.meter.atBrim && !suspended && !archive.isLeisure && previewStart == nil && archive.breakUntil == nil {
            if overflow == nil {
                overflow = TideOverflow(began:start.addingTimeInterval(before.timeToBrim(at:archive.pace)),after:pulse,finishingJump:retreat?.finishingJump)
            }
        } else {
            if before.atBrim && !archive.meter.atBrim, let overflow {
                retreat = TideRetreat(from:overflow,at:start,carrying:retreat?.finishingJump)
            }
            overflow = nil
        }
        if let previous = retreat, date.timeIntervalSince(previous.began) >= TideOverflow.jumpDuration { retreat = nil }
        if let previous = pulse, date.timeIntervalSince(previous.date) >= max(TidePulse.duration,TideOverflow.jumpPeriod) {
            pulse = nil
        }
    }

    private func tick() {
        guard !archive.isLeisure else { return }
        refresh()
        followFront()
        if !suspended { expireClosedWindows() }
        if let start = previewStart {
            let age = now.timeIntervalSince(start)
            if age >= DemoTide.duration { previewStart = nil }
            else if let index = DemoTide.events.lastIndex(where: { $0.0 <= age }), index != previewSoundIndex {
                previewSoundIndex = index
                audio.play(archive.sound, rising: DemoTide.events[index].1.rising)
            }
        }
        if lastUptime - lastWrite >= 10 { persist() }
        publish()
    }

    private func followFront() {
        guard !archive.isLeisure else { return }
        follow(suspended ? nil : NSWorkspace.shared.frontmostApplication)
    }

    private func follow(_ running: NSRunningApplication?) {
        guard !archive.isLeisure else { return }
        let trusted = windowRecognition && checkWindowTrust()
        if trusted != windowPermission {
            clearWindowReading()
            windowPermission = trusted
        }
        guard !suspended, let running, let app = Self.identify(running) else {
            if activePID != nil { cancelScan() }
            activePID = nil
            session.focus(nil)
            return
        }
        let pid = running.processIdentifier
        if recentProcess?.processIdentifier != pid {
            recentProcess = running
            recentKey = nil
        }
        if activePID != pid {
            cancelScan()
            activePID = pid
            // Do not attribute the new app's time to the old window while asking macOS for its focus.
            session.focus(nil)
        }
        if !trusted || archive.wholeAppRule(for:app) != nil {
            if scan != nil { cancelScan() }
            let needsKey = archive.wholeAppRule(for:app) == nil && archive.windowRules.contains { $0.field == .window && $0.app?.id == app.id }
            let key = needsKey ? WindowReader.frontKey(pid:pid) : nil
            if let key { recentKey = key }
            session.focus(app,window:key.map { WindowDetails(key:$0) })
            return
        }
        guard scan == nil else { return }
        let generation = scanGeneration, read = readWindow
        scan = Task.detached(priority: .utility) { [weak self] in
            guard !Task.isCancelled else { return }
            let details = read(pid, app.id)
            guard !Task.isCancelled else { return }
            await self?.received(details, from: app, pid: pid, generation: generation)
        }
    }

    private func received(_ details: WindowDetails?, from app: TideApp, pid: pid_t, generation: Int) {
        guard generation == scanGeneration else { return }
        scan = nil
        guard !archive.isLeisure, !suspended, windowRecognition, activePID == pid,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
        refresh()
        if checkWindowTrust() {
            if let key = details?.key { recentKey = key }
            let needsKey = archive.windowRules.contains { $0.field == .window && $0.app?.id == app.id }
            let detail = details ?? (needsKey ? WindowReader.frontKey(pid:pid).map { WindowDetails(key:$0) } : nil)
            session.focus(app, window:detail)
        } else {
            clearWindowReading()
            windowPermission = false
            session.focus(app)
        }
        publish()
    }

    private func cancelScan() {
        scanGeneration &+= 1
        scan?.cancel()
        scan = nil
    }

    private func clearWindowReading() {
        cancelScan()
        activePID = nil
        session.forgetWindow()
    }

    func setWindowRecognition(_ enabled: Bool) {
        guard !archive.isLeisure, enabled != windowRecognition else { return }
        refresh()
        clearWindowReading()
        windowRecognition = enabled
        defaults.set(enabled, forKey: "tide.recognizeWindows.v1")
        if enabled && !checkWindowTrust() { WindowReader.requestPermission() }
        followFront()
        publish()
    }

    func openWindowPermissionSettings() {
        guard !archive.isLeisure else { return }
        WindowReader.requestPermission()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func saveWindowRule(_ rule: WindowRule, confirming confirmed: [WindowRule] = []) -> RuleSaveResult {
        if let key = rule.windowKey, !containsWindow(key) { return .windowClosed }
        refresh()
        let result = session.saveWindowRule(rule,confirming:confirmed)
        if result == .saved {
            if timer != nil { followFront() }
            persist()
            publish()
        }
        return result
    }

    func removeWindowRule(_ id: UUID) {
        refresh()
        session.removeWindowRule(id)
        if timer != nil { followFront() }
        persist()
        publish()
    }

    func setOtherTide(_ tide: OtherTide) {
        refresh()
        session.setOtherTide(tide)
        persist()
        publish()
    }

    @discardableResult private func changeMode(_ edit: (inout TideSession) -> Bool) -> Bool {
        refresh()
        let oldID = archive.activeProfileID, wasPlaying = archive.isLeisure
        guard edit(&session) else { return false }
        if oldID != archive.activeProfileID || wasPlaying != archive.isLeisure {
            modeRevision &+= 1
            cancelScan()
            activePID = nil
            previewStart = nil
            previewSoundIndex = nil
            pulse = nil
            overflow = nil
            retreat = nil
            corrected = false
            audio.stop()
            leisureStart = archive.isLeisure ? now : nil
            if archive.isLeisure {
                recentProcess = nil
                recentKey = nil
                windowPermission = false
            } else if timer != nil { followFront() }
        }
        persist()
        publish()
        return true
    }

    func selectProfile(_ id: UUID) { changeMode { $0.activateProfile(id) } }
    func toggleLeisure() {
        if archive.isLeisure { selectProfile(archive.activeProfileID) }
        else { changeMode { $0.enterLeisure(); return true } }
    }
    func addProfile(_ name: String, copyCurrent: Bool) -> Bool { changeMode { $0.addProfile(name,copyCurrent:copyCurrent) } }
    func renameProfile(_ id: UUID, to name: String) -> Bool { changeMode { $0.renameProfile(id,to:name) } }
    func deleteProfile(_ id: UUID) { changeMode { $0.deleteProfile(id) } }

    private func publish() {
        objectWillChange.send()
        indicatorChanged?()
    }

    func preview(_ on: Bool) {
        guard !archive.isLeisure else { return }
        refresh()
        previewStart = on ? Date() : nil
        previewSoundIndex = nil
        pulse = nil
        overflow = nil
        retreat = nil
        publish()
    }

    func display(at date: Date) -> TideFrame {
        if archive.isLeisure || suspended { return TideFrame(height:archive.meter.height) }
        if let start = previewStart {
            let demo = DemoTide(start: start, now: date)
            return TideFrame(height:demo.height,pulse:demo.pulse,overflow:demo.overflow,retreat:demo.retreat)
        }
        guard archive.breakUntil == nil else { return TideFrame(height:archive.meter.height) }
        var meter = archive.meter
        let elapsed = min(1.25, max(0, date.timeIntervalSince(now)))
        if session.role == .rising { meter.rise(elapsed * archive.pace.riseRate) }
        if session.role == .falling { meter.ebb(elapsed * archive.pace.ebbRate) }
        let visiblePulse = TidePulse.crossed(from:archive.meter,to:meter,since:now,pace:archive.pace) ?? pulse
        let spill = meter.atBrim ? overflow ?? TideOverflow(began:now.addingTimeInterval(archive.meter.timeToBrim(at:archive.pace)),after:visiblePulse,finishingJump:retreat?.finishingJump) : nil
        var visibleRetreat = retreat
        if archive.meter.atBrim && !meter.atBrim, let overflow {
            visibleRetreat = TideRetreat(from:overflow,at:now,carrying:retreat?.finishingJump)
        }
        return TideFrame(height:meter.height,pulse:visiblePulse,overflow:spill,retreat:visibleRetreat)
    }

    func setTiming(_ pace: TideTiming, saving: Bool = true) {
        if archive.pace != pace {
            refresh()
            session.setTiming(pace)
            publish()
        }
        if saving { persist() }
    }

    func saveTiming() { persist() }

    func toggleRest() {
        guard !archive.isLeisure else { return }
        refresh()
        if archive.breakUntil != nil { session.endBreak() }
        else { session.beginBreak(at: now) }
        overflow = nil
        pulse = nil
        retreat = nil
        persist()
        publish()
    }

    func correctVisit() {
        guard !archive.isLeisure else { return }
        refresh()
        corrected = session.markRecentAsWork()
        if corrected { overflow = nil; pulse = nil; retreat = nil }
        persist()
        publish()
    }

    func chooseSound(_ sound: TideSound) {
        session.setSound(sound)
        persist()
        publish()
    }

    func audition(rising: Bool = true) { audio.play(archive.sound, rising: rising) }

    private func persist() {
        lastWrite = lastUptime
        guard written != archive, let bytes = try? JSONEncoder().encode(archive) else { return }
        defaults.set(bytes, forKey: key)
        written = archive
    }

    func stop() {
        refresh()
        clearWindowReading()
        persist()
        timer?.invalidate()
        timer = nil
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
    }
}
