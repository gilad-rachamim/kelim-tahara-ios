import XCTest
@testable import Tahara

/// התאריכים הצפויים חושבו בנפרד (System.Globalization.HebrewCalendar): 1.11.2026 = כ"א חשון תשפ"ז, יום ראשון
@MainActor
final class TaharaTests: XCTestCase {
    private var store: Store!

    override func setUp() async throws {
        store = Store()
        store.wipe()
    }

    override func tearDown() async throws { store.wipe() }

    private func sighting(_ ymd: String, _ part: String = "day") throws -> Sighting {
        let d = try XCTUnwrap(Engine.shared.draft(ymd: ymd, part: part, time: "", city: "yerushalaim", near: ""))
        return Sighting(abs: d.abs, onah: d.onah)
    }

    private func record(_ preset: String, _ days: [String]) throws {
        store.update { $0.preset = preset }
        for d in days { XCTAssertTrue(store.add(try sighting(d))) }
    }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testEngineLoads() {
        XCTAssertEqual(Engine.shared.error, "")
        XCTAssertEqual(store.presets.count, 5)
        XCTAssertEqual(store.cities.count, 14)
    }

    func testSephardiDates() throws {
        try record("sephardi_ovadia", ["2026-11-01"])
        let whens = store.report.onot.map(\.when).joined(separator: "\n")
        XCTAssertTrue(whens.contains("(30.11.2026)"), "day 30: \(whens)")
        XCTAssertTrue(whens.contains("(1.12.2026)"), "same Hebrew day next month: \(whens)")
        let m = try XCTUnwrap(store.report.mikveh)
        XCTAssertTrue(m.hefsek.contains("(4.11.2026)"), m.hefsek)
        XCTAssertTrue(m.clean.contains("(5.11.2026)") && m.clean.contains("(11.11.2026)"), m.clean)
        XCTAssertTrue(m.tevilaSub.contains(" 11.11.2026,"), m.tevilaSub)
    }

    func testMoroccoAndAshkenazWaitFiveDays() throws {
        for preset in ["morocco", "ashkenaz"] {
            store.wipe()
            try record(preset, ["2026-11-01"])
            let m = try XCTUnwrap(store.report.mikveh)
            XCTAssertTrue(m.hefsek.contains("(5.11.2026)"), "\(preset): \(m.hefsek)")
            XCTAssertTrue(m.tevilaSub.contains(" 12.11.2026,"), "\(preset): \(m.tevilaSub)")
        }
    }

    func testTevilaPostponedOnYomKippur() throws {
        // 21.9.2026 = י' תשרי. ראייה ב-10.9 נותנת טבילה בליל כיפור, ולכן נדחית ללילה הבא
        try record("sephardi_ovadia", ["2026-09-10"])
        let m = try XCTUnwrap(store.report.mikveh)
        XCTAssertTrue(m.tevilaSub.contains(" 21.9.2026,"), m.tevilaSub)
        XCTAssertTrue(m.alerts.joined().contains("יום הכיפורים"))
    }

    func testInterval() throws {
        // 1.11 ו-29.11: הפלגה 29 (שני הימים נספרים), והיעד 27.12
        try record("sephardi_ovadia", ["2026-11-01", "2026-11-29"])
        XCTAssertEqual(store.report.seen.first?.gap, "הפלגה: 29 ימים")
        XCTAssertTrue(store.report.onot.contains { $0.when.contains("(27.12.2026)") })
    }

    func testOlderSightingAddedLaterKeepsCurrentCycle() throws {
        // כך האפליקציה מבקשת: קודם האחרונה, אחר כך הקודמות
        try record("sephardi_ovadia", ["2026-11-29"])
        let current = try XCTUnwrap(store.report.mikveh?.tevilaAbs)
        XCTAssertTrue(store.add(try sighting("2026-11-01")))
        XCTAssertEqual(store.report.mikveh?.tevilaAbs, current, "mikveh moved back to an old cycle")
    }

    func testDuplicateRemoveAndPersistence() throws {
        try record("sephardi_ovadia", ["2026-11-01"])
        XCTAssertFalse(store.add(try sighting("2026-11-01")))
        XCTAssertEqual(store.state.sightings.count, 1)
        XCTAssertEqual(Store().state.sightings, store.state.sightings, "not saved to disk")
        store.remove(at: 0)
        XCTAssertNil(store.report.mikveh)
        XCTAssertTrue(Store().state.sightings.isEmpty)
    }

    func testOwnHefsekDay() throws {
        try record("sephardi_ovadia", ["2026-11-01"])
        let later = try sighting("2026-11-06").abs
        store.update { $0.cycle.hefsek = later }
        let m = try XCTUnwrap(store.report.mikveh)
        XCTAssertEqual(m.hefsekYmd, "2026-11-06")
        XCTAssertTrue(m.tevilaSub.contains(" 13.11.2026,"), m.tevilaSub)
    }

    func testClockTimes() throws {
        // שעון ישראל, מתורגם לאזור הזמן של המכשיר (בענן הוא לא ישראלי)
        func local(_ israel: String) throws -> String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(identifier: "Asia/Jerusalem")
            f.dateFormat = "yyyy-MM-dd HH:mm"
            let date = try XCTUnwrap(f.date(from: "2026-11-01 \(israel)"))
            f.timeZone = .current
            f.dateFormat = "HH:mm"
            return f.string(from: date)
        }
        func draft(_ time: String, _ near: String = "") throws -> Draft {
            try XCTUnwrap(Engine.shared.draft(ymd: "2026-11-01", part: "day", time: local(time), city: "yerushalaim", near: near))
        }
        let base = try sighting("2026-11-01").abs
        let noon = try draft("12:00")
        XCTAssertEqual([noon.onah, "\(noon.abs - base)", noon.askNear], ["day", "0", ""])
        let night = try draft("20:00")
        XCTAssertEqual([night.onah, "\(night.abs - base)", night.askNear], ["night", "1", ""])
        // השקיעה בירושלים ב-1.11 בסביבות 16:55
        XCTAssertEqual(try draft("16:45").askNear, "sunset")
        XCTAssertTrue(try draft("16:45", "between").doubt)
        XCTAssertEqual(try draft("16:45", "after").onah, "night")
    }
}
