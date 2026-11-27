import Foundation

func localized(_ key: String, _ arguments: CVarArg...) -> String {
    let text = Bundle.main.localizedString(forKey:key,value:key,table:nil)
    return arguments.isEmpty ? text : String(format:text,arguments:arguments)
}

enum InterfaceLanguage: String, CaseIterable {
    case system, english = "en", simplifiedChinese = "zh-Hans"

    var title: String {
        switch self {
        case .system: return localized("System default")
        case .english: return "English"
        case .simplifiedChinese: return "简体中文"
        }
    }

    static func selection(in defaults: UserDefaults, domain: String) -> Self {
        let languages = defaults.persistentDomain(forName:domain)?["AppleLanguages"] as? [String]
        guard let first = languages?.first else { return .system }
        if first.hasPrefix("en") { return .english }
        if first.hasPrefix("zh") { return .simplifiedChinese }
        return .system
    }

    func save(in defaults: UserDefaults) {
        if self == .system { defaults.removeObject(forKey:"AppleLanguages") }
        else { defaults.set([rawValue],forKey:"AppleLanguages") }
    }
}
