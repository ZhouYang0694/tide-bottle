import Foundation

enum ProfileTests {
    static func run() throws {
        let app = TideApp(id:"task.editor",name:"编辑器")
        let one = WindowKey(pid:41,processStart:72,number:1), two = WindowKey(pid:41,processStart:72,number:2)
        let white1 = WindowRule(field:.window,app:app,action:.allowlist,windowKey:one)!
        let black1 = WindowRule(field:.window,app:app,action:.blocklist,windowKey:one)!
        let white2 = WindowRule(field:.window,app:app,action:.allowlist,windowKey:two)!
        var old = TideArchive()
        old.meter.rise(120)
        let oldRules = try JSONSerialization.jsonObject(with:JSONEncoder().encode([white1]))
        let legacy = try JSONSerialization.data(withJSONObject:[
            "meter":["seconds":120], "sound":"glass", "windowRules":oldRules, "otherTide":"ebb"
        ])
        let loaded = try JSONDecoder().decode(TideArchive.self,from:legacy)
        precondition(loaded.profiles.map(\.name) == ["日常工作","写作","开发"] && !loaded.isLeisure)
        precondition(loaded.windowRules == [white1] && loaded.meter == old.meter && loaded.otherTide == .ebb && loaded.sound == .glass)
        var s = TideSession(archive:loaded)
        let a = s.archive.activeProfileID, now = Date()
        s.focus(app,window:.init(key:one))
        s.advance(by:30,ending:now)
        precondition(s.role == .falling && s.archive.meter.height == 0.75)
        precondition(s.addProfile(" 任务 B ",copyCurrent:false))
        let b = s.archive.activeProfileID
        precondition(s.archive.activeProfile.name == "任务 B" && s.archive.windowRules.isEmpty && s.role == nil)
        precondition(s.saveWindowRule(black1) == .saved && s.saveWindowRule(white2) == .saved)
        precondition(s.role == .rising)
        s.advance(by:30,ending:now)
        precondition(s.archive.meter.height == 1)
        s.focus(app,window:.init(key:two))
        precondition(s.role == .falling)
        s.setOtherTide(.rise)
        precondition(!s.addProfile("任务 B",copyCurrent:true) && !s.renameProfile(b,to:"   "))
        precondition(s.addProfile("副本",copyCurrent:true))
        let copy = s.archive.activeProfileID
        precondition(s.archive.windowRules == [black1,white2] && s.archive.otherTide == .rise)
        precondition(s.saveWindowRule(white1) == .confirmMove([black1]))
        precondition(s.saveWindowRule(white1,confirming:[black1]) == .saved)
        precondition(s.activateProfile(b) && s.archive.windowRules == [black1,white2])
        precondition(s.activateProfile(a) && s.archive.windowRules == [white1] && s.archive.otherTide == .ebb)
        precondition(s.renameProfile(a,to:"任务 A") && !s.renameProfile(a,to:"任务 B"))
        s.focus(app,window:.init(key:one))
        precondition(s.role == .falling)
        precondition(s.activateProfile(b) && s.role == .rising)
        s.advance(by:15,ending:now)
        let beforePlay = s.archive.meter, recent = s.archive.recent
        s.beginBreak(at:now)
        s.enterLeisure()
        s.focus(app,window:.init(key:one))
        s.advance(by:36_000,ending:now.addingTimeInterval(36_000))
        precondition(s.archive.isLeisure && s.role == nil && s.lastExternal == nil && s.archive.breakUntil == nil)
        precondition(s.archive.meter == beforePlay && s.archive.recent == recent && !s.markRecentAsWork())
        let stored = try JSONEncoder().encode(s.archive)
        let restored = try JSONDecoder().decode(TideArchive.self,from:stored)
        precondition(restored == s.archive)
        s = TideSession(archive:restored)
        precondition(s.activateProfile(b) && !s.archive.isLeisure && s.archive.meter == beforePlay)
        s.focus(app,window:.init(key:one))
        precondition(s.role == .rising)
        s.expireWindows([two])
        precondition(s.archive.profiles.allSatisfy { !$0.rules.contains(white2) })
        precondition(s.deleteProfile(copy) && s.archive.activeProfileID == b)
        precondition(s.deleteProfile(b) && s.archive.activeProfileID == a && s.archive.meter == beforePlay)
        var only = TideSession()
        precondition(!only.deleteProfile(only.archive.activeProfileID))
        print("通过旧名单迁移、A/B 两个窗口反向分类、模式复制隔离、跨模式清理、娱乐暂停、重启及原水位恢复。")
    }
}
