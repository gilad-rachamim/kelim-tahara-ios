import SwiftUI

/// מסגרת אחידה לגיליון: כותרת, כפתור סגירה וגלילה
struct SheetFrame<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form { content }
                .scrollContentBackground(.hidden)
                .background(Color.pearl)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } } }
        }
    }
}

struct AddView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var part = "day"
    @State private var hasTime = false
    @State private var time = Date()
    @State private var near = ""
    @State private var nearType = ""
    @State private var message = ""

    private func draft(near: String) -> Draft? {
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        let clock = hasTime ? String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) : ""
        return Engine.shared.draft(ymd: date.ymd, part: part, time: clock, city: store.state.city, near: near)
    }

    var body: some View {
        let d = draft(near: near)
        let ask = hasTime ? (draft(near: "")?.askNear ?? "") : ""
        SheetFrame(title: "לרשום ראייה") {
            Section("מתי") {
                DatePicker("תאריך", selection: $date, in: ...Date(), displayedComponents: .date)
                Toggle("אני יודעת את השעה", isOn: $hasTime)
                if hasTime {
                    DatePicker("שעה", selection: $time, displayedComponents: .hourAndMinute)
                } else {
                    Picker("חלק היום", selection: $part) {
                        Text("ביום (מהנץ עד השקיעה)").tag("day")
                        Text("בערב או בלילה שאחרי היום הזה").tag("eve")
                        Text("לפנות בוקר, לפני הנץ").tag("dawn")
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
            }
            if !ask.isEmpty {
                Section(ask == "sunset" ? "השעה קרובה לשקיעה. מתי זה היה?" : "השעה קרובה לנץ. מתי זה היה?") {
                    Picker("", selection: $near) {
                        Text(ask == "sunset" ? "לפני השקיעה" : "לפני הנץ").tag("before")
                        Text(ask == "sunset" ? "אחרי צאת הכוכבים" : "אחרי הנץ").tag("after")
                        Text(ask == "sunset" ? "ביניהם / לא בטוחה" : "לא בטוחה").tag("between")
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
            }
            Section("נרשם כ") {
                if let d, ask.isEmpty || !near.isEmpty {
                    Text(d.text)
                    if d.doubt { Text("ספק בשעה – שואלים רב.").foregroundStyle(Color.rose) }
                } else {
                    Text("בוחרים למעלה מתי בדיוק.").foregroundStyle(.secondary)
                }
                if !message.isEmpty { Text(message).foregroundStyle(Color.rose) }
            }
            Button {
                guard let d, ask.isEmpty || !near.isEmpty else { message = "בוחרים אם זה היה לפני או אחרי."; return }
                if d.future { message = "התאריך בעתיד."; return }
                if store.add(Sighting(abs: d.abs, onah: d.onah, doubt: d.doubt ? true : nil)) {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    dismiss()
                } else {
                    message = "הראייה הזאת כבר רשומה."
                }
            } label: {
                Text("לשמור").font(.headline).frame(maxWidth: .infinity)
            }
        }
        .onChange(of: hasTime) { near = ""; message = "" }
        .onChange(of: time) { near = ""; message = "" }
        .onChange(of: date) { near = ""; message = "" }
    }
}

struct ResultsView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let r = store.report
        SheetFrame(title: "העונות שלי") {
            if !r.needRav.isEmpty {
                Section("שואלים רב") { ForEach(r.needRav, id: \.self) { Text($0) } }
            }
            if !r.fixed.isEmpty { Section { Text(r.fixed) } }
            Section("עונות הפרישה לפי הסדר") {
                if r.onot.isEmpty {
                    Text(store.state.status["pregnant"] == true ? "בהריון שהוכר לא מחשבים עונות – שואלים רב." : "אין עונות לחשב כרגע.")
                }
                ForEach(Array(r.onot.enumerated()), id: \.offset) { _, o in
                    DisclosureGroup {
                        ForEach(o.why, id: \.self) { Text($0).font(.footnote) }
                        Text("חובה לבדוק בעונה הזאת. אם לא בדקה – אסורה לשמש עד שתבדוק.").font(.footnote)
                        if o.past && !o.orZarua {
                            Button("העונה עברה בלי ראייה") { _ = store.add(Sighting(abs: o.abs, onah: o.onah, missed: true)) }
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(o.label).font(.headline)
                            Text(o.when).font(.subheadline)
                            if o.doubt { Text("ספק – שואלים רב").font(.caption).foregroundStyle(Color.rose) }
                        }
                        .opacity(o.past ? 0.55 : 1)
                    }
                }
            }
            Section("הראיות שנרשמו (להחליק למחיקה)") {
                ForEach(r.seen, id: \.index) { s in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.text)
                        if !s.gap.isEmpty { Text(s.gap).font(.caption).foregroundStyle(.secondary) }
                        if s.doubt { Text("ספק בשעה").font(.caption).foregroundStyle(Color.rose) }
                    }
                    .swipeActions { Button("למחוק", role: .destructive) { store.remove(at: s.index) } }
                }
            }
            Section {
                ShareLink(item: r.ravText) { Label("לשלוח שאלה לרב", systemImage: "paperplane") }
            } footer: {
                Text("ההודעה כוללת רק תאריכים עבריים ואת השיטה – בלי שם ובלי טלפון. אפשר לקרוא אותה לפני השליחה.")
            }
        }
    }
}

struct MikvehView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        SheetFrame(title: "הפסק, נקיים וטבילה") {
            if let m = store.report.mikveh {
                Section("ליל הטבילה") {
                    Text(m.tevila).font(.title.weight(.bold)).foregroundStyle(Color.sageText)
                    Text(m.tevilaSub)
                }
                Section("הפסק טהרה") {
                    Text(m.hefsek)
                    DatePicker("עשיתי ביום אחר", selection: Binding(
                        get: { Date.from(ymd: m.hefsekYmd) },
                        set: { day in
                            let d = Engine.shared.draft(ymd: day.ymd, part: "day", time: "", city: store.state.city, near: "")
                            store.update { $0.cycle.hefsek = d?.abs }
                        }), in: Date.from(ymd: m.earliestYmd)..., displayedComponents: .date)
                }
                Section("שבעה נקיים") { Text(m.clean) }
                Section("טבילה") { Text("בלילה שאחרי היום השביעי, אחרי צאת הכוכבים. לא טובלים ביום השביעי.") }
                if !m.alerts.isEmpty {
                    Section("שימו לב") { ForEach(m.alerts, id: \.self) { Text($0).foregroundStyle(Color.rose) } }
                }
                if let p = store.preset, !p.dochak.isEmpty {
                    Section("במקרה של דוחק") { Text(p.dochak).font(.footnote) }
                }
                Section { Text("ראית דם בתוך השבעה, אפילו בסוף היום השביעי – מתחילים מחדש מהפסק טהרה (שו\"ע יו\"ד קצו, י). רושמים את התאריך החדש.").font(.footnote) }
            } else {
                Text("אחרי רישום ראייה יופיעו כאן ההפסק, הנקיים וליל הטבילה.")
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("faceLock") private var faceLock = false
    @State private var confirmWipe = false
    private let statuses = [("pregnant", "הריון שהוכר"), ("nursing", "מניקה"), ("menopause", "גיל המעבר"),
                            ("pill", "נוטלת גלולות"), ("guf", "וסת הגוף"), ("tashmish", "דם מחמת תשמיש")]

    var body: some View {
        SheetFrame(title: "הגדרות") {
            Section("לפי מי לחשב") {
                ForEach(store.presets) { p in
                    Button { store.update { $0.preset = p.id } } label: {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.name).font(.headline)
                                Text(p.desc).font(.footnote).foregroundStyle(.secondary)
                                if store.state.preset == p.id {
                                    ForEach(p.notes, id: \.self) { Text($0).font(.footnote).foregroundStyle(Color.sageText) }
                                }
                            }
                            .multilineTextAlignment(.leading)
                            Spacer()
                            if store.state.preset == p.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.sageText) }
                        }
                        .foregroundStyle(Color.ink)
                    }
                }
            }
            Section("מקום (לזמני השקיעה)") {
                Picker("עיר", selection: Binding(get: { store.state.city }, set: { c in store.update { $0.city = c } })) {
                    ForEach(store.cities) { Text($0.name).tag($0.id) }
                }
            }
            Section("מצב מיוחד") {
                ForEach(statuses, id: \.0) { key, name in
                    Toggle(name, isOn: Binding(get: { store.state.status[key] == true },
                                               set: { on in store.update { $0.status[key] = on ? true : nil } }))
                }
            }
            Section {
                Toggle("נעילה ב-Face ID", isOn: Binding(get: { faceLock }, set: { on in Lock.open { if $0 { faceLock = on } } }))
                Toggle("תזכורות שקטות", isOn: Binding(get: { store.reminders }, set: { store.setReminders($0) }))
            } header: {
                Text("פרטיות")
            } footer: {
                Text("הנתונים נשמרים רק בטלפון. בתזכורת לא מופיע שום פרט.")
            }
            Section {
                Button("למחוק את כל הנתונים", role: .destructive) { confirmWipe = true }
            } footer: {
                Text("חלק ממיזם הכלים של גילעד רחמים. בחינם, בלי הגבלה, בלי הרשמה, בלי פרסומות. האפליקציה אינה מחליפה רב.")
            }
        }
        .confirmationDialog("למחוק את כל הנתונים? אי אפשר לשחזר.", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("למחוק", role: .destructive) { store.wipe() }
            Button("ביטול", role: .cancel) {}
        }
    }
}

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0
    private let pages = [
        ("לוח טהרה", "לוח חודש עברי שמראה את עונות הפרישה, הנקיים וליל הטבילה."),
        ("רושמים ראייה – וזהו", "כפתור אחד למטה. כדאי לרשום גם ראיות קודמות, כדי שהחישוב יהיה מלא."),
        ("רק שלך", "הנתונים נשארים בטלפון. אפשר לנעול ב-Face ID. בהגדרות בוחרים לפי מי לחשב. בכל ספק שואלים רב.")
    ]

    var body: some View {
        ZStack {
            Color.sage.ignoresSafeArea()
            VStack(spacing: 28) {
                HStack { Spacer(); Button("דלג", action: done).font(.headline) }
                Spacer()
                Ripples().frame(width: 200, height: 200)
                Text(pages[page].0).font(.largeTitle.weight(.bold))
                Text(pages[page].1).font(.title3).multilineTextAlignment(.center)
                Spacer()
                Button {
                    if page < pages.count - 1 { withAnimation { page += 1 } } else { done() }
                } label: {
                    Text(page < pages.count - 1 ? "הבא" : "להתחיל")
                        .font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(Color(red: 0.23, green: 0.37, blue: 0.3))
                        .background(.white, in: Capsule())
                }
            }
            .foregroundStyle(.white)
            .padding(28)
        }
    }
}
