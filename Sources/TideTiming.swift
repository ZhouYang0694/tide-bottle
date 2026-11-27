import Foundation

struct TideTiming: Codable, Equatable {
    let fullSeconds: Int
    let ebbSeconds: Int
    var riseRate: Double { WaterMeter.marks[3] / Double(fullSeconds) }
    var ebbRate: Double { WaterMeter.ebbStep / Double(ebbSeconds) }

    init(fullSeconds: Int = 480, ebbSeconds: Int = 120) {
        self.fullSeconds = max(1,fullSeconds)
        self.ebbSeconds = max(1,ebbSeconds)
    }

    private func secondsAtRise(_ mark: TimeInterval) -> Int {
        let full = Int(WaterMeter.marks[3])
        // Round up for display without overflowing at the longest supported duration.
        let remainder = (fullSeconds % full) * Int(mark)
        return (fullSeconds / full) * Int(mark) + (remainder + full - 1) / full
    }
    var markTimes: [Int] { WaterMeter.marks.dropFirst().map(secondsAtRise) }
    var timeAboveThirdMark: Int { secondsAtRise(WaterMeter.brimSeconds - WaterMeter.marks[3]) }

    private enum CodingKeys: String, CodingKey { case fullSeconds, fullMinutes, ebbSeconds }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        func readSeconds(_ key: CodingKeys) -> Int? {
            if let whole = try? c.decode(Int.self,forKey:key), whole > 0 { return whole }
            return (try? c.decode(Double.self,forKey:key)).flatMap(TideDuration.roundedSeconds)
        }
        let minutes = try? c.decode(Double.self,forKey:.fullMinutes)
        self.init(fullSeconds:readSeconds(.fullSeconds) ?? minutes.flatMap { TideDuration.roundedSeconds($0 * 60) } ?? 480,
                  ebbSeconds:readSeconds(.ebbSeconds) ?? 120)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy:CodingKeys.self)
        try c.encode(fullSeconds,forKey:.fullSeconds)
        try c.encode(ebbSeconds,forKey:.ebbSeconds)
    }
}

enum TideDuration {
    static let sliderRange = 1...3600
    private static let digits = CharacterSet(charactersIn:"0123456789")
    private static let units: [(String, Int)] = [
        ("小时",3600),("时",3600),("hours",3600),("hour",3600),("hrs",3600),("hr",3600),("h",3600),("分钟",60),("分",60),("minutes",60),("minute",60),("mins",60),("min",60),("m",60),("秒钟",1),("秒",1),("seconds",1),("second",1),("secs",1),("sec",1),("s",1)
    ]

    static func roundedSeconds(_ value: TimeInterval) -> Int? {
        guard value > 0, let whole = Int(exactly:value.rounded()) else { return nil }
        return max(1,whole)
    }

    private static func adding(_ count: Int, unit: Int, to total: Int) -> Int? {
        guard count <= (Int.max - total) / unit else { return nil }
        return total + count * unit
    }

    static func parse(_ input: String) -> Int? {
        let text = input.precomposedStringWithCompatibilityMapping.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
        guard let seconds = text.contains(":") ? parseClock(text) : parseUnits(text), seconds >= 1 else { return nil }
        return seconds
    }

    private static func parseClock(_ text: String) -> Int? {
        let parts = text.components(separatedBy:":").map { $0.trimmingCharacters(in:.whitespaces) }
        guard (2...3).contains(parts.count) else { return nil }
        var total = 0
        for (index,part) in parts.enumerated() {
            guard part.unicodeScalars.allSatisfy(digits.contains), let n = Int(part), index == 0 || n < 60,
                  let next = adding(total,unit:60,to:n) else { return nil }
            total = next
        }
        return total
    }

    private static func parseUnits(_ text: String) -> Int? {
        let scan = Scanner(string:text)
        var total = 0, previous = Int.max
        while !scan.isAtEnd {
            guard let token = scan.scanCharacters(from:digits), let number = Int(token) else { return nil }
            if scan.isAtEnd { return previous == Int.max ? number : nil }
            guard let (_,scale) = units.first(where:{ scan.scanString($0.0) != nil }), scale < previous,
                  let next = adding(number,unit:scale,to:total) else { return nil }
            total = next
            previous = scale
        }
        return total
    }

    static func clock(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let prefix = minutes >= 60 ? "\(minutes / 60):" + String(format:"%02d",minutes % 60) : String(minutes)
        return prefix + ":" + String(format:"%02d",seconds % 60)
    }

    static func scaleLabel(_ seconds: Int) -> String {
        if seconds.isMultiple(of:3600) { return localized("%@ hr", String(seconds / 3600)) }
        if seconds.isMultiple(of:60) { return localized("%@ min", String(seconds / 60)) }
        if seconds < 60 { return localized("%@ sec", String(seconds)) }
        return clock(seconds)
    }
}
