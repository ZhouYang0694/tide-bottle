import Foundation

enum WindowRuleTests {
    static func run() throws {
        let app = TideApp(id:"test.chatgpt",name:"ChatGPT")
        let other = TideApp(id:"test.other",name:"ChatGPT")
        let browser = TideApp(id:"com.apple.Safari",name:"Safari")
        let key = WindowKey(pid:1,processStart:100,number:32)
        let twin = WindowKey(pid:1,processStart:100,number:33)
        let first = WindowDetails(title:"潮汐瓶设计",windowID:32,key:key)
        let second = WindowDetails(title:"潮汐瓶设计",windowID:33,key:twin)
        let whole = WindowRule(field:.application,app:app,action:.allowlist)!
        let word = WindowRule(field:.title,value:"潮汐瓶",app:app,action:.blocklist)!
        let exact = WindowRule(field:.window,app:app,action:.allowlist,windowKey:key)!
        let site = WindowRule(field:.domain,value:"https://ChatGPT.com/chat",action:.allowlist)!
        precondition(whole.action.role == .falling && word.action.role == .rising)
        precondition(whole.action.role == .falling && word.action.role == .rising)
        precondition(WindowRule(field:.application,action:.allowlist) == nil)
        precondition(WindowRule(field:.window,app:app,action:.blocklist) == nil)
        precondition(WindowRule(field:.title,value:" ",action:.allowlist) == nil)
        precondition(WindowRule(field:.title,value:" ",app:app,action:.allowlist)!.sameCondition(as:whole))
        precondition(!exact.sameCondition(as:word))
        precondition(site.value == "chatgpt.com")

        var session = TideSession()
        precondition(session.saveWindowRule(word) == .saved)
        let now = Date(timeIntervalSince1970:100)
        session.focus(app,window:first)
        precondition(session.role == .rising)
        session.advance(by:120,ending:now)
        precondition(session.archive.meter.height == 1)
        precondition(session.saveWindowRule(exact) == .saved)
        precondition(session.role == .falling)
        session.advance(by:60,ending:now.addingTimeInterval(60))
        precondition(abs(session.archive.meter.height - 0.5) < 0.000001)
        session.focus(app,window:.init(title:"改了标题",key:key))
        precondition(session.role == .falling)
        session.focus(app,window:second)
        precondition(session.role == .rising)
        session.focus(other,window:first)
        precondition(session.role == nil)
        session.focus(app,window:.init(title:"新的标题",key:.init(pid:1,processStart:101,number:32)))
        precondition(session.role == nil)
        session.focus(app,window:first)
        let changed = WindowRule(id:exact.id,field:.window,app:app,action:.blocklist,windowKey:key)!
        let before = session.archive
        precondition(session.saveWindowRule(changed) == .confirmMove([exact]))
        precondition(session.archive == before && session.role == .falling)
        precondition(session.saveWindowRule(changed,confirming:[exact]) == .saved)
        precondition(session.role == .rising)
        precondition(session.archive.windowRules.filter { $0.sameCondition(as:exact) }.count == 1)
        precondition(session.saveWindowRule(exact,confirming:[exact]) == .confirmMove([changed]))
        session.removeWindowRule(changed.id)
        precondition(session.role == .rising && session.archive.windowRules.contains(word))
        precondition(session.saveWindowRule(whole) == .saved)
        precondition(session.role == .falling && session.lastExternal?.window == nil)
        session.focus(app,window:second)
        precondition(session.decision(for:session.focusContext!) == .window(whole))
        let opposite = WindowRule(field:.application,app:app,action:.blocklist)!
        precondition(session.saveWindowRule(opposite) == .confirmMove([whole]))
        precondition(session.saveWindowRule(opposite,confirming:[whole]) == .saved)
        precondition(session.archive.windowRules.filter { $0.sameCondition(as:whole) }.count == 1 && session.role == .rising)
        session.removeWindowRule(opposite.id)

        let global = WindowRule(field:.title,value:"视频",action:.blocklist)!
        precondition(session.saveWindowRule(global) == .saved && session.saveWindowRule(site) == .saved)
        session.focus(browser,window:.init(title:"视频",domain:"www.chatgpt.com"))
        precondition(session.role == .rising)
        session.focus(browser,window:.init(title:"其他",domain:"chatgpt.com"))
        precondition(session.role == .falling)
        for host in ["notchatgpt.com","chatgpt.com.example.org"] {
            session.focus(browser,window:.init(domain:host))
            precondition(session.role == nil)
        }
        session.setOtherTide(.rise)
        precondition(session.role == .rising)
        session.setOtherTide(.ebb)
        precondition(session.role == .falling)
        session.focus(nil)
        precondition(session.role == nil)
        session.focus(browser)
        precondition(session.decision(for:session.focusContext!) == .otherwise(.ebb))

        let privateTitle = "unsaved secret window 8CF11"
        session.focus(browser,window:.init(title:privateTitle,domain:"private.example",key:key))
        let bytes = try JSONEncoder().encode(session.archive)
        let raw = String(decoding:bytes,as:UTF8.self)
        precondition(!raw.contains(privateTitle) && !raw.contains("private.example"))
        let restored = try JSONDecoder().decode(TideArchive.self,from:bytes)
        precondition(restored == session.archive)

        let legacy = Data(#"{"rules":[{"app":{"id":"a","name":"A"},"role":"falling"},{"app":{"id":"b","name":"B"},"role":"rising"}],"meter":{"seconds":300},"sound":"drop","windowRules":[{"id":"04521DF7-3051-4AAA-B6FC-6AA7F2FFA21A","field":"application","value":"","app":{"id":"a","name":"A"},"action":"allowlist"},{"id":"D0334323-9D8F-4816-9B97-3DB11488327A","field":"domain","value":"work.example","action":"ebb"},{"id":"452249B2-7DD6-4156-922D-973699179975","field":"title","value":"quiet","action":"hold"}]}"#.utf8)
        let migrated = try JSONDecoder().decode(TideArchive.self,from:legacy)
        precondition(migrated.windowRules.count == 4 && migrated.meter.height == 2 && migrated.sound == .drop)
        let white = migrated.wholeAppRule(for:.init(id:"a",name:"renamed"))!
        precondition(white.action == .allowlist && white.action.role == .falling)
        precondition(migrated.wholeAppRule(for:.init(id:"b",name:"B"))?.action == .blocklist)
        precondition(migrated.windowRules.contains { $0.field == .domain && $0.action == .allowlist })
        precondition(migrated.windowRules.contains { $0.field == .title && $0.action == .hold })
        let storedActions = Data(#"["allowlist","blocklist","rise","ebb","hold"]"#.utf8)
        let decodedActions = try JSONDecoder().decode([WindowAction].self,from:storedActions)
        precondition(decodedActions == [.allowlist,.blocklist,.blocklist,.allowlist,.hold])
        let again = try JSONDecoder().decode(TideArchive.self,from:JSONEncoder().encode(migrated))
        precondition(again == migrated)
        precondition(WebDomain.pattern("x..org") == nil && WebDomain.pattern("hello world") == nil)
        precondition(WebDomain.host(of:"file:///secret.txt") == nil && WebDomain.pattern("example.com@evil.example") == nil)
        print("通过双名单方向、整应用、单窗口重命名与隔离、标题、域名、去重、移动确认、默认选项和旧存档迁移测试。")
    }
}
