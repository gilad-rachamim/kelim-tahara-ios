import SwiftUI
import UserNotifications
import LocalAuthentication

/// הנתונים נשמרים רק בטלפון, בקובץ מוצפן כשהמכשיר נעול.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var state = TaharaState()
    @Published private(set) var report = Report()
    @Published var reminders = UserDefaults.standard.bool(forKey: "reminders")
    let demo = UserDefaults.standard.bool(forKey: "demo")
    let presets = Engine.shared.presets()
    let cities = Engine.shared.cities()

    private var file: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("luach.json")
    }

    init() {
        if demo {
            seed()
        } else if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode(TaharaState.self, from: data) {
            state = saved
        }
        report = Engine.shared.compute(state)
    }

    var preset: Preset? { presets.first { $0.id == state.preset } }

    func update(_ change: (inout TaharaState) -> Void) {
        change(&state)
        report = Engine.shared.compute(state)
        if !demo, let data = try? JSONEncoder().encode(state) {
            try? data.write(to: file, options: [.atomic, .completeFileProtection])
        }
        scheduleReminders()
    }

    /// מחזיר false אם הראייה כבר רשומה
    func add(_ q: Sighting) -> Bool {
        if state.sightings.contains(where: { $0.abs == q.abs && $0.onah == q.onah && $0.missed != true }) { return false }
        update { s in
            s.sightings.append(q)
            Store.sort(&s.sightings)
            // ראייה ישנה שמוסיפים אחר כך לא מחזירה את הטבילה למחזור קודם
            if q.missed != true, let last = s.sightings.last(where: { $0.missed != true }), s.cycle.start != last.abs {
                s.cycle = Cycle(start: last.abs, hefsek: nil)
            }
        }
        return true
    }

    func remove(at index: Int) {
        update { s in
            guard s.sightings.indices.contains(index) else { return }
            let gone = s.sightings.remove(at: index)
            if s.cycle.start == gone.abs { s.cycle = Cycle() }
        }
    }

    func wipe() {
        update { $0 = TaharaState() }
        try? FileManager.default.removeItem(at: file)
        setReminders(false)
    }

    private static func sort(_ list: inout [Sighting]) {
        list.sort { ($0.abs, $0.onah == "night" ? 0 : 1) < ($1.abs, $1.onah == "night" ? 0 : 1) }
    }

    // MARK: תזכורות – בלי שום פרט במסך הנעילה

    func setReminders(_ on: Bool) {
        guard on else { return save(reminders: false) }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { self.save(reminders: ok) }
        }
    }

    private func save(reminders on: Bool) {
        reminders = on
        UserDefaults.standard.set(on, forKey: "reminders")
        scheduleReminders()
    }

    func scheduleReminders() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard reminders, !demo else { return }
        for (i, ms) in report.remindAt.prefix(30).enumerated() {
            let date = Date(timeIntervalSince1970: ms / 1000)
            guard date > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = "תזכורת"
            content.body = "יש משהו בלוח שלך היום."
            content.sound = .default
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            center.add(UNNotificationRequest(identifier: "t\(i)", content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
    }

    private func seed() {
        state.preset = "sephardi_ovadia"
        for back in [62, 33, 3] {
            let day = Calendar.current.date(byAdding: .day, value: -back, to: Date()) ?? Date()
            if let d = Engine.shared.draft(ymd: day.ymd, part: "day", time: "", city: state.city, near: "") {
                state.sightings.append(Sighting(abs: d.abs, onah: d.onah))
                state.cycle = Cycle(start: d.abs, hefsek: nil)
            }
        }
    }
}

/// נעילה ב-Face ID או בקוד המכשיר. אם אין קוד במכשיר – אין מה לנעול.
enum Lock {
    static func open(_ done: @escaping (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return done(true) }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "פתיחת הלוח") { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }
}
