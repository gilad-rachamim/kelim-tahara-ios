import XCTest

final class TaharaUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    // UITEST_RESET נקרא באפליקציה רק בתוך #if DEBUG
    private func launch(reset: Bool = true, skipGuide: Bool = true) {
        app.launchEnvironment = reset ? ["UITEST_RESET": "1"] : [:]
        app.launchArguments = skipGuide ? ["-seenGuide", "YES"] : []
        app.launch()
    }

    private func relaunch(skipGuide: Bool = true) {
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.terminate()
        launch(reset: false, skipGuide: skipGuide)
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true // מדווחים, לא מפילים
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func el(_ parts: String...) -> XCUIElement {
        let all = parts.map { NSPredicate(format: "label CONTAINS %@", $0) }
        return app.descendants(matching: .any).matching(NSCompoundPredicate(andPredicateWithSubpredicates: all)).firstMatch
    }

    private func drag(up: Bool) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.7 : 0.45))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.45 : 0.7))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// גולל עד שהרכיב על המסך (בטקסט ענק כמעט הכול מתחת לקו)
    @discardableResult
    private func reveal(_ e: XCUIElement, _ name: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        _ = e.waitForExistence(timeout: 3)
        for i in 0..<30 {
            if e.exists && e.isHittable { return e }
            // למעלה מהמסך – חוזרים; לא נמצא אחרי הרבה גלילות – מנסים גם חזרה
            let back = e.exists ? e.frame.midY < app.frame.height * 0.4 : i >= 18
            drag(up: !back)
        }
        XCTFail("not on screen: \(name)", file: file, line: line)
        return e
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        reveal(app.buttons[label].firstMatch, label, file: file, line: line).tap()
    }

    private func tapContaining(_ part: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        reveal(button.waitForExistence(timeout: 3) ? button : el(part), part, file: file, line: line).tap()
    }

    private func flip(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = reveal(app.switches[label].firstMatch, label, file: file, line: line)
        let inner = row.switches.firstMatch
        if inner.exists { inner.tap() } else { row.tap() }
    }

    private func see(_ part: String, _ wait: TimeInterval = 10) -> Bool { el(part).waitForExistence(timeout: wait) }

    private func gone(_ e: XCUIElement) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: e)
        return XCTWaiter().wait(for: [done], timeout: 8) == .completed
    }

    private func allowAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 8) { allow.tap() } // אושר כבר בבדיקה קודמת – אין חלון
    }

    // MARK: תאריכים – מחושבים כאן בלוח של אפל, בלי הקוד של האפליקציה

    private var greg: Calendar { Calendar(identifier: .gregorian) }
    private func day(_ offset: Int) -> Date { greg.date(byAdding: .day, value: offset, to: greg.startOfDay(for: Date()).addingTimeInterval(43200))! }
    private func format(_ d: Date, _ f: String) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX"); df.calendar = greg; df.dateFormat = f
        return df.string(from: d)
    }
    private func dmy(_ offset: Int) -> String { format(day(offset), "d.M.yyyy") }
    private func dm(_ offset: Int) -> String { format(day(offset), "d.M") }

    /// ליל הטבילה מתחיל בערב היום הלועזי; אם היום העברי שאחריו הוא כיפור או תשעה באב – נדחה
    private func tevilaEve(_ offset: Int) -> Int {
        var hebrew = Calendar(identifier: .hebrew)
        hebrew.locale = Locale(identifier: "en_US_POSIX")
        var eve = offset
        for _ in 0..<3 {
            let c = hebrew.dateComponents([.month, .day], from: day(eve + 1))
            let kippur = c.month == 1 && c.day == 10
            let av = c.month == 12 && (c.day == 9 || (c.day == 10 && greg.component(.weekday, from: day(eve + 1)) == 1))
            if kippur || av { eve += 1 } else { break }
        }
        return eve
    }

    private func choose(_ preset: String) {
        tap("הגדרות")
        sleep(1) // לחיצה בזמן שהגיליון עוד עולה הולכת לאיבוד
        tapContaining(preset)
        sleep(1)
        tap("סגור")
        XCTAssertTrue(gone(app.buttons["סגור"]), "settings not closed")
    }

    private func openAdd() {
        tap("לרשום ראייה")
        sleep(1) // כמו בהגדרות: לחיצה על "לשמור" בזמן שהגיליון עוד עולה הולכת לאיבוד
    }

    private func record() {
        openAdd()
        tap("לשמור")
    }

    func testGuideOnceOnly() {
        launch(skipGuide: false)
        audit("0-guide")
        tap("הבא")
        tap("הבא")
        tap("להתחיל")
        XCTAssertTrue(see("עוד אין ראיות"))
        relaunch(skipGuide: false)
        XCTAssertTrue(see("עוד אין ראיות"))
        XCTAssertFalse(app.buttons["דלג"].exists, "guide shown again")
    }

    func testMainButtonAsksForMethodFirst() {
        launch()
        audit("1-empty")
        tap("לרשום ראייה")
        XCTAssertTrue(see("לפי מי לחשב"), "no method chosen yet, settings should open")
    }

    func testRecordSightingShowsDatesAndSurvivesRelaunch() {
        launch()
        choose("ספרדים – לפי הרב עובדיה")
        openAdd()
        XCTAssertTrue(see("(\(dmy(0)))"), "preview of today")
        audit("2-add")
        tap("לשמור")
        // עונה בינונית: יום ל', כלומר היום ועוד 29. הפסק: היום הרביעי. טבילה: ליל היום ה-11 ובערב שלפניו
        XCTAssertTrue(el("הפרישה הקרובה", "(\(dmy(29)))").waitForExistence(timeout: 10), "onah on day 30")
        XCTAssertTrue(el("טבילה:", "(\(dmy(3)))").exists, "hefsek on day 4")
        audit("3-home")
        XCTAssertTrue(el("· \(dm(0))", "ראייה").exists, "today not marked in calendar")
        tapContaining("טבילה:")
        XCTAssertTrue(see("ליל הטבילה"))
        reveal(el("מוצאי יום", " \(format(day(tevilaEve(10)), "d.M.yyyy")),"), "tevila night")
        audit("4-mikveh")
        tap("סגור")
        relaunch()
        XCTAssertTrue(el("הפרישה הקרובה", "(\(dmy(29)))").waitForExistence(timeout: 10), "lost after relaunch")
        XCTAssertTrue(el("טבילה:", "(\(dmy(3)))").exists)
    }

    func testDuplicateRefusedAndDeleteBySwipe() {
        launch()
        choose("ספרדים – לפי הרב עובדיה")
        record()
        XCTAssertTrue(see("הפרישה הקרובה"))
        record()
        reveal(el("הראייה הזאת כבר רשומה."), "duplicate message")
        tap("סגור")
        tapContaining("הפרישה הקרובה")
        audit("5-results")
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "(\(dmy(0))) – ביום")).firstMatch
        reveal(row, "recorded sighting row")
        row.swipeRight()
        if !app.buttons["למחוק"].waitForExistence(timeout: 3) { row.swipeLeft() }
        tap("למחוק")
        XCTAssertTrue(gone(row), "row still there")
        tap("סגור")
        XCTAssertTrue(see("עוד אין ראיות"))
        relaunch()
        XCTAssertTrue(see("עוד אין ראיות"), "deleted sighting came back")
    }

    func testEveningOptionCountsAsNextHebrewDay() {
        launch()
        choose("ספרדים – לפי הרב עובדיה")
        openAdd()
        tapContaining("בערב או בלילה")
        reveal(el("מהשקיעה של יום", " \(dmy(0)) "), "recorded as night starting today")
        tap("לשמור")
        XCTAssertTrue(el("טבילה:", "(\(dmy(4)))").waitForExistence(timeout: 10), "day 1 is tomorrow, hefsek day 4")
    }

    func testMoroccoWaitsFiveDaysAndCityKept() {
        launch()
        choose("מרוקו")
        record()
        XCTAssertTrue(el("טבילה:", "(\(dmy(4)))").waitForExistence(timeout: 10), "hefsek on day 5")
        tap("הגדרות")
        let city = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "ירושלים")).firstMatch
        reveal(city, "city picker").tap()
        tap("אילת")
        tap("סגור")
        relaunch()
        tapContaining("טבילה:")
        reveal(el("בערך", "באילת"), "tzeit for chosen city")
    }

    func testPregnancyStopsCalculation() {
        launch()
        choose("ספרדים – לפי הרב עובדיה")
        record()
        tap("הגדרות")
        flip("הריון שהוכר")
        tap("סגור")
        tapContaining("העונות והרשומות")
        reveal(el("בהריון שהוכר לא מחשבים עונות"), "pregnancy notice")
    }

    func testWipeAllData() {
        launch()
        choose("ספרדים – לפי הרב עובדיה")
        record()
        XCTAssertTrue(see("הפרישה הקרובה"))
        tap("הגדרות")
        tap("למחוק את כל הנתונים")
        tap("למחוק")
        tap("סגור")
        XCTAssertTrue(see("עוד אין ראיות"))
        relaunch()
        XCTAssertTrue(see("עוד אין ראיות"))
        tap("לרשום ראייה")
        XCTAssertTrue(see("לפי מי לחשב"), "method should be wiped too")
    }

    func testMonthNavigation() {
        launch()
        // שם החודש העברי לפי אפל
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .hebrew); df.locale = Locale(identifier: "he_IL"); df.dateFormat = "MMMM"
        let now = df.string(from: day(0))
        let title = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "תשפ")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        let first = title.label
        XCTAssertTrue(first.contains(now), "\(first) should be \(now)")
        tap("החודש הבא")
        XCTAssertNotEqual(title.label, first)
        tap("החודש הקודם")
        XCTAssertEqual(title.label, first)
    }
}
