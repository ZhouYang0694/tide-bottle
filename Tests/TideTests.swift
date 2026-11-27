import Foundation

@main enum TideTests {
    static func main() throws {
        try LocalizationTests.run()
        try WindowRuleTests.run()
        try ProfileTests.run()
        try TimingTests.run()
        try OverflowTests.run()
        func near(_ actual: Double, _ expected: Double, _ message: String) {
            precondition(abs(actual - expected) < 0.000001, "\(message): \(actual) vs \(expected)")
        }
        let game = TideApp(id: "test.game", name: "游戏"), chat = TideApp(id: "test.chat", name: "闲聊")
        let work = TideApp(id: "test.work", name: "写作"), other = TideApp(id: "test.other", name: "其他")
        let now = Date(timeIntervalSince1970: 50_000)
        var s = TideSession()
        s.setRule(game, role: .rising); s.setRule(chat, role: .rising); s.setRule(work, role: .falling)
        s.focus(game); s.advance(by: 60, ending: now); near(s.archive.meter.height, 0.5, "gradual first rise")
        s.focus(other); s.advance(by: 999, ending: now); near(s.archive.meter.height, 0.5, "unlisted app pauses")
        s.focus(chat); s.advance(by: 150, ending: now); near(s.archive.meter.height, 1.5, "combined foreground time")
        s.focus(work); s.advance(by: 30, ending: now); near(s.archive.meter.height, 1.25, "continuous ebb")
        s.advance(by: 30, ending: now); near(s.archive.meter.height, 1, "ebb reaches a mark")
        s.focus(game); s.advance(by: 360, ending: now); near(s.archive.meter.height, 3, "third printed mark")
        s.advance(by: 90, ending: now); near(s.archive.meter.height, 3.75, "rise into the neck")
        s.advance(by: 90, ending: now); near(s.archive.meter.height, 4, "overflow saturation")
        s.focus(work); s.advance(by: 60, ending: now); near(s.archive.meter.height, 3.5, "half a falling mark")
        precondition(s.markRecentAsWork()); near(s.archive.meter.height, 0, "replay corrected time after saturation and retreat")
        s.focus(game); s.advance(by: 150, ending: now)
        s.focus(nil); precondition(s.markRecentAsWork()); s.focus(game)
        precondition(s.role == .falling); s.advance(by: 15, ending: now); precondition(s.archive.recent == nil)
        s.focus(other); s.focus(game); precondition(s.role == .rising)
        s.advance(by: 120, ending: now); near(s.archive.meter.height, 1, "next visit resets correction")
        s.beginBreak(at: now)
        s.advance(by: 200, ending: now.addingTimeInterval(200)); near(s.archive.meter.height, 1, "rest")
        s.advance(by: 150, ending: now.addingTimeInterval(350)); near(s.archive.meter.seconds, 170, "only post-rest time counts")
        s.advance(by: 1000, ending: now.addingTimeInterval(1350), enabled: false); near(s.archive.meter.seconds, 170, "sleep")
        s.beginBreak(at: now); s.endBreak(); precondition(s.archive.breakUntil == nil)
        s.setRule(game, role: .falling); precondition(s.role == .falling)
        s.setRule(game, role: nil); precondition(s.role == nil)
        s.setSound(.glass); precondition(s.archive.sound == .glass)
        let data = try JSONEncoder().encode(s.archive)
        let restored = try JSONDecoder().decode(TideArchive.self, from: data)
        precondition(restored == s.archive)
        let c = TideCrossing.last
        precondition(c(0.98, 1.0) == TideCrossing(mark: 1, rising: true))
        precondition(c(1.0, 1.01) == nil && c(3, 3) == nil && c(3, 2.99) == nil)
        precondition(c(2.05, 1.95) == TideCrossing(mark: 2, rising: false))
        precondition(c(0.1, 0) == TideCrossing(mark: 0, rising: false))
        for mark in 1...3 {
            let n = Double(mark)
            precondition(c(n - 0.1, n + 0.0001)?.mark == mark)
        }
        let pulse = TidePulse(crossing: .init(mark: 1, rising: true), date: now)
        for t in [0.35, 1.05, 1.75] { near(pulse.brightness(at: now.addingTimeInterval(t), reduceMotion: false), 1, "three pulses") }
        for t in [0.0, 0.7, 1.4, 2.11] { near(pulse.brightness(at: now.addingTimeInterval(t), reduceMotion: false), 0, "pulse valleys") }
        precondition(pulse.brightness(at: now.addingTimeInterval(1), reduceMotion: true) == 1)
        var all = WaterMeter()
        for _ in 0..<480 { all.rise(1) }
        near(all.height, 3, "all rising ticks")
        for _ in 0..<180 { all.ebb(1) }
        near(all.height, 1.5, "all falling ticks")
        all.ebb(9999); near(all.height, 0, "empty clamp")
        let legacy = Data(#"{"rules":[],"meter":{"seconds":300},"sound":"glass"}"#.utf8)
        let prior = try JSONDecoder().decode(TideArchive.self, from: legacy)
        near(prior.meter.height, 2, "previous version restores its water line")
        precondition(prior.pace == TideTiming() && prior.sound == .glass)
        var tuned = TideSession()
        tuned.setRule(game, role: .rising); tuned.setRule(work, role: .falling)
        tuned.setTiming(.init(fullSeconds:240,ebbSeconds:60))
        tuned.focus(game); tuned.advance(by:60,ending:now)
        near(tuned.archive.meter.height,1,"adjusted first mark")
        tuned.focus(work); tuned.advance(by:30,ending:now)
        near(tuned.archive.meter.height,0.5,"adjusted recession")
        var full = TideArchive(); full.meter.rise(480)
        var replay = TideSession(archive:full)
        replay.setRule(game,role:.rising); replay.setRule(work,role:.falling)
        replay.setTiming(.init(fullSeconds:240,ebbSeconds:60)); replay.focus(game)
        replay.advance(by:30,ending:now); replay.setTiming(.init(fullSeconds:480,ebbSeconds:240))
        replay.advance(by:60,ending:now); replay.focus(work); replay.advance(by:30,ending:now)
        precondition(replay.markRecentAsWork())
        near(replay.archive.meter.height,2.125,"corrections keep the rate that applied to each interval")
        for (elapsed,h) in [(0.0,0.0),(3,1),(7.5,2),(12,3),(13.5,3.5),(15,4),(22,4),(25,3),(28,2),(31,1),(34,0),(35,0)] {
            near(DemoTide(start:now,now:now.addingTimeInterval(elapsed)).height,h,"demo water line")
        }
        precondition(DemoTide(start:now,now:now.addingTimeInterval(12.8)).pulse?.crossing == TideCrossing(mark:3,rising:true))
        print("通过连续涨退潮、可调速度、旧存档、纠正、休息、刻度闪烁与演示时间线。")
    }
}

private extension TideSession {
    mutating func setRule(_ app: TideApp, role: TideRole?) {
        if let role {
            let rule = WindowRule(field:.application,app:app,action:WindowAction(tide:role))!
            if case .confirmMove(let existing) = saveWindowRule(rule) {
                precondition(saveWindowRule(rule,confirming:existing) == .saved)
            }
        } else if let current = archive.wholeAppRule(for:app) {
            removeWindowRule(current.id)
        }
    }
}
