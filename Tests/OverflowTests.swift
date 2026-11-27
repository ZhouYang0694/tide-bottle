import Foundation

enum OverflowTests {
    static func run() throws {
        let start = Date(timeIntervalSinceReferenceDate:100)
        let black = TideApp(id:"test.rise",name:"涨潮"), white = TideApp(id:"test.ebb",name:"退潮")
        var saved = TideArchive()
        saved.meter = try JSONDecoder().decode(WaterMeter.self,from:Data(#"{"seconds":480}"#.utf8))
        precondition(saved.meter.height == 3 && !saved.meter.atBrim)
        saved.insert(WindowRule(field:.application,app:black,action:.blocklist)!)
        saved.insert(WindowRule(field:.application,app:white,action:.allowlist)!)
        var s = TideSession(archive:saved)
        s.setTiming(.init(fullSeconds:504,ebbSeconds:120))
        precondition(s.archive.pace.timeAboveThirdMark == 126 && TideTiming(fullSeconds:1).timeAboveThirdMark == 1)
        precondition(TideTiming(fullSeconds:Int.max).timeAboveThirdMark == Int.max/4 + 1)
        s.focus(black); s.advance(by:63,ending:start)
        precondition(s.archive.meter.height == 3.5)
        s.focus(nil); s.advance(by:999,ending:start)
        precondition(s.archive.meter.height == 3.5)
        s.focus(black); s.advance(by:63,ending:start)
        precondition(s.archive.meter.atBrim && s.archive.meter.height == 4)
        s.advance(by:3000,ending:start)
        let atTop = s.archive
        let reopened = try JSONDecoder().decode(TideArchive.self,from:JSONEncoder().encode(atTop))
        precondition(reopened == atTop && reopened.meter.seconds == WaterMeter.brimSeconds)
        s.focus(white); s.advance(by:1,ending:start)
        precondition(!s.archive.meter.atBrim && s.archive.meter.height > 3)
        s.advance(by:119,ending:start); precondition(abs(s.archive.meter.height-3) < 1e-8)
        precondition(TideCrossing.last(from:3.01,to:3) == .init(mark:3,rising:false))
        precondition(TideCrossing.last(from:3.9,to:4) == nil && TideCrossing.last(from:4,to:4) == nil)
        var correction = TideSession(archive:reopened)
        correction.focus(black); correction.advance(by:1000,ending:start)
        precondition(correction.markRecentAsWork() && correction.archive.meter.height == 0)

        var quick = WaterMeter(); let empty = quick
        quick.rise(600)
        let fast = TideTiming(fullSeconds:1)
        let crossing = TidePulse.crossed(from:empty,to:quick,since:start,pace:fast)!
        precondition(crossing.crossing == .init(mark:3,rising:true) && crossing.date == start.addingTimeInterval(1))
        let spill = TideOverflow(began:start.addingTimeInterval(empty.timeToBrim(at:fast)),after:crossing)
        precondition(spill.began == start.addingTimeInterval(1.25))
        func jump(_ seconds: Double, pulse: TidePulse? = nil) -> Double? {
            TideOverflow.jumpFraction(at:start.addingTimeInterval(seconds),pulse:pulse,overflow:spill)
        }
        precondition(abs(jump(1.9,pulse:crossing)! - 0.5) < 1e-6 && jump(3.05) == nil)
        for i in 0..<24 {
            let t = 3.25 + Double(i)*TideOverflow.jumpPeriod
            precondition(abs(jump(t + 0.9)! - 0.5) < 1e-6 && jump(t + 2) == nil)
        }
        let down = TidePulse(crossing:.init(mark:3,rising:false),date:start)
        precondition(TideOverflow.jumpFraction(at:start,pulse:down,overflow:nil) == nil)
        precondition(DemoTide(start:start,now:start.addingTimeInterval(14.99)).overflow == nil)
        precondition(DemoTide(start:start,now:start.addingTimeInterval(18)).overflow != nil)
        precondition(DemoTide(start:start,now:start.addingTimeInterval(22.01)).overflow == nil)
        let lastApex = start.addingTimeInterval(22.65)
        let last = DemoTide(start:start,now:lastApex)
        precondition(last.overflow == nil && last.finishingJump == start.addingTimeInterval(21.75))
        precondition(last.retreat?.began == start.addingTimeInterval(22) && last.retreat?.overflow.began == start.addingTimeInterval(15))
        precondition(DemoTide(start:start,now:start.addingTimeInterval(24)).retreat == nil)
        let betweenJumps = TideRetreat(from:TideOverflow(began:start),at:start.addingTimeInterval(2))
        precondition(betweenJumps.finishingJump == nil && betweenJumps.overflow.began == start)
        let fraction = TideOverflow.jumpFraction(at:lastApex,pulse:last.pulse,overflow:last.overflow,finishingJump:last.finishingJump)
        precondition(abs(fraction! - 0.5) < 1e-6)
        precondition(TideOverflow.jumpFraction(at:start.addingTimeInterval(23.6),pulse:nil,overflow:nil,finishingJump:last.finishingJump) == nil)
        print("通过第三刻度以上的涨退潮、瓶口溢水、连续跳跃、旧水位恢复和高速提醒衔接。")
    }
}
