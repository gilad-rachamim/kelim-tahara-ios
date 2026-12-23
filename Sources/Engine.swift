import Foundation
import JavaScriptCore

struct Sighting: Codable, Equatable {
    var abs: Int
    var onah: String
    var doubt: Bool?
    var missed: Bool?
}

struct Cycle: Codable {
    var start: Int?
    var hefsek: Int?
}

struct TaharaState: Codable {
    var preset: String?
    var city = "yerushalaim"
    var sightings: [Sighting] = []
    var status: [String: Bool] = [:]
    var cycle = Cycle()
}

struct Preset: Decodable, Identifiable {
    let id, name, desc, dochak: String
    let unverified, sources, notes: [String]
}

struct City: Decodable, Identifiable { let id, name: String }

struct Draft: Decodable {
    let abs: Int
    let onah: String
    let doubt: Bool
    let askNear, sunset, sunrise, tzeit, text: String
    let future: Bool
}

struct Onah: Decodable {
    let abs: Int
    let onah: String
    let past, doubt, orZarua: Bool
    let label, when: String
    let why: [String]
}

struct Seen: Decodable {
    let index: Int
    let text, gap: String
    let missed, doubt: Bool
}

struct Mikveh: Decodable {
    let tevila, tevilaSub, hefsek, hefsekYmd, earliestYmd, clean: String
    let cleanStart, tevilaAbs: Int
    let alerts: [String]
}

struct Report: Decodable {
    var onot: [Onah] = []
    var needRav: [String] = []
    var fixed = ""
    var seen: [Seen] = []
    var mikveh: Mikveh?
    var remindAt: [Double] = []
    var ravText = ""
}

struct DayCell: Decodable, Identifiable {
    let abs: Int
    let heb, greg, ymd: String
    let dow: Int
    let today, shabbat, chag: Bool
    let holiday: String
    let marks: [String]
    var id: Int { abs }
}

struct MonthPage: Decodable {
    var title = ""
    var days: [DayCell] = []
}

/// אותם קבצי JavaScript כמו באתר, רצים בתוך האפליקציה. אין כאן חישוב הלכתי ב-Swift.
final class Engine {
    static let shared = Engine()
    private let context: JSContext = JSContext()
    private(set) var error = ""

    private init() {
        context.exceptionHandler = { [weak self] _, value in self?.error = value?.toString() ?? "JS" }
        context.evaluateScript("var window = this, self = this, console = { log: function () {}, warn: function () {}, error: function () {} };")
        for name in ["hebcal", "tahara-core", "bridge"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
                  let code = try? String(contentsOf: url, encoding: .utf8) else {
                error = "חסר קובץ \(name)"
                continue
            }
            context.evaluateScript(code, withSourceURL: url)
        }
    }

    private func call<T: Decodable>(_ method: String, _ args: [Any]) -> T? {
        guard let text = context.objectForKeyedSubscript("TB")?.invokeMethod(method, withArguments: args)?.toString(),
              let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func json<T: Encodable>(_ value: T) -> String {
        (try? JSONEncoder().encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    func presets() -> [Preset] { call("presets", []) ?? [] }
    func cities() -> [City] { call("cities", []) ?? [] }
    func compute(_ state: TaharaState) -> Report { call("compute", [json(state)]) ?? Report() }
    func month(_ state: TaharaState, offset: Int) -> MonthPage { call("month", [json(state), offset]) ?? MonthPage() }

    func draft(ymd: String, part: String, time: String, city: String, near: String) -> Draft? {
        call("draft", [json(["ymd": ymd, "part": part, "time": time, "city": city, "near": near])])
    }
}

extension Date {
    private static let ymdFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    var ymd: String { Date.ymdFormat.string(from: self) }
    static func from(ymd: String) -> Date { ymdFormat.date(from: ymd) ?? Date() }
}
