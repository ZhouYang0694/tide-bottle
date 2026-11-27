import Foundation

enum LocalizationTests {
    static func run() throws {
        let args = CommandLine.arguments
        guard let flag = args.firstIndex(of:"--expect-language"), flag + 1 < args.count else {
            preconditionFailure("Pass a language when running the bundled tests")
        }
        let english = args[flag+1] == "en"
        precondition(Bundle.main.preferredLocalizations.first == args[flag+1])
        precondition(localized("Tide Bottle") == (english ? "Tide Bottle" : "桌角潮汐瓶"))
        precondition(WindowAction.allowlist.label == (english ? "Allowlist (Ebb)" : "白名单（退潮）"))
        precondition(WindowAction.blocklist.label == (english ? "Blocklist (Rise)" : "黑名单（涨潮）"))
        precondition(TideDuration.scaleLabel(60) == (english ? "1 min" : "1 分钟"))
        for sample in ["1 minute 30 seconds","1m 30s","1 分 30 秒","1:30"] {
            precondition(TideDuration.parse(sample) == 90)
        }
        let original = TideArchive.starter
        let labels = english ? ["Everyday work","Writing","Development"] : ["日常工作","写作","开发"]
        precondition(original.profiles.map(\.displayName) == labels)
        var data = try JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as! [String:Any]
        var old = data["profiles"] as! [[String:Any]]
        for index in old.indices { old[index].removeValue(forKey:"nameKind") }
        data["profiles"] = old
        let restored = try JSONDecoder().decode(TideArchive.self,from:JSONSerialization.data(withJSONObject:data))
        precondition(restored.profiles.map(\.displayName) == labels && restored.activeProfileID == original.activeProfileID)
        let named = WorkProfile(name:"写作")
        let roundTrip = try JSONDecoder().decode(WorkProfile.self,from:JSONEncoder().encode(named))
        precondition(roundTrip.displayName == "写作")
        var session = TideSession(archive:restored)
        precondition(session.renameProfile(restored.activeProfileID,to:"Desk 100%"))
        precondition(session.archive.activeProfile.displayName == "Desk 100%")
        let suite = "tide.localization." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        InterfaceLanguage.english.save(in:defaults)
        precondition(InterfaceLanguage.selection(in:defaults,domain:suite) == .english)
        InterfaceLanguage.simplifiedChinese.save(in:defaults)
        precondition(InterfaceLanguage.selection(in:defaults,domain:suite) == .simplifiedChinese)
        InterfaceLanguage.system.save(in:defaults)
        precondition(InterfaceLanguage.selection(in:defaults,domain:suite) == .system)
        print("Localization tests passed (\(args[flag+1])).")
    }
}
