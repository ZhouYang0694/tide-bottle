import Foundation

enum TimingTests {
    static func run() throws {
        let valid: [(String,Int)] = [
            ("1",1),("90",90),("1 分 30 秒",90),("1:30",90),("１：３０",90),
            ("1小时2分钟3秒",3723),("1:02:03",3723),("0:59",59),("2h",7200),("180:00",10800),
            (String(Int.max),Int.max)
        ]
        for (input,expected) in valid {
            precondition(TideDuration.parse(input) == expected,input)
            precondition(TideDuration.parse(TideDuration.clock(expected)) == expected)
        }
        for input in ["","0","90.5","1:30.5","１：３０．５","1分30.5秒","1.5 分钟","2.0","0.1","-3","nan","1e309",
                      "1:60","1:2:60","1:60:10","3::10","3:","1.5:30","1分2分","一会儿","2秒x","2秒3","1 2",
                      String(Int.max) + " 小时",String(Int.max) + ":59","123456789012345678901234567890"] {
            precondition(TideDuration.parse(input) == nil,input)
        }
        let old = Data(#"{"meter":{"seconds":120},"sound":"glass","timing":{"fullMinutes":17,"ebbSeconds":75}}"#.utf8)
        let previousArchive = try JSONDecoder().decode(TideArchive.self,from:old)
        precondition(previousArchive.pace == TideTiming(fullSeconds:1020,ebbSeconds:75))
        precondition(previousArchive.meter.height == 1 && previousArchive.sound == .glass)
        let partiallyInvalid = Data(#"{"fullSeconds":"bad","fullMinutes":12,"ebbSeconds":45.25}"#.utf8)
        let recovered = try JSONDecoder().decode(TideTiming.self,from:partiallyInvalid)
        precondition(recovered == TideTiming(fullSeconds:720,ebbSeconds:45))
        let fractional = Data(#"{"fullSeconds":90.5,"ebbSeconds":0.187}"#.utf8)
        let rounded = try JSONDecoder().decode(TideTiming.self,from:fractional)
        precondition(rounded.fullSeconds == 91 && rounded.ebbSeconds == 1)
        let encodedTiming = try JSONEncoder().encode(rounded)
        precondition(!String(decoding:encodedTiming,as:UTF8.self).contains("."))
        precondition(TideDuration.roundedSeconds(504.187) == 504 && TideDuration.roundedSeconds(17.75) == 18)
        precondition(rounded.markTimes == [23,57,91] && rounded.markTimes.map(TideDuration.clock) == ["0:23","0:57","1:31"])
        precondition(TideTiming(fullSeconds:1).markTimes == [1,1,1])
        precondition(TideTiming(fullSeconds:Int.max).markTimes.last == Int.max)
        let black = TideApp(id:"test.rise",name:"游戏"), white = TideApp(id:"test.ebb",name:"编辑器")
        var session = TideSession()
        precondition(session.saveWindowRule(WindowRule(field:.application,app:black,action:.blocklist)!) == .saved)
        precondition(session.saveWindowRule(WindowRule(field:.application,app:white,action:.allowlist)!) == .saved)
        session.setTiming(.init(fullSeconds:91,ebbSeconds:18))
        session.focus(black)
        session.advance(by:22.75,ending:Date())
        precondition(abs(session.archive.meter.height-1) < 0.000001)
        session.advance(by:68.25,ending:Date())
        precondition(session.archive.meter.height == 3)
        session.focus(white)
        session.advance(by:9,ending:Date())
        precondition(abs(session.archive.meter.height-2.5) < 0.000001)
        let bytes = try JSONEncoder().encode(session.archive)
        let restored = try JSONDecoder().decode(TideArchive.self,from:bytes)
        precondition(restored == session.archive && !String(decoding:bytes,as:UTF8.self).contains("fullMinutes"))
        print("通过整秒输入、滑条取整、刻度显示、旧版小数迁移、实际涨退潮速度和重开恢复测试。")
    }
}
