import SwiftUI

enum Panel: String, Identifiable {
    case add, results, mikveh, settings
    var id: String { rawValue }
}

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var guide = false
    @State private var panel: Panel?
    @State private var offset = 0
    @State private var picked: DayCell?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if !Engine.shared.error.isEmpty { Text("שגיאה: \(Engine.shared.error)").foregroundStyle(Color.rose) }
                    calendar
                    nextCards
                    Text("הלוח הוא כלי עזר ואינו מחליף רב. בכל ספק שואלים.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(16)
            }
            .background(Color.pearl)
            .navigationTitle("לוח טהרה")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { guide = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("הדרכה")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { panel = .settings } label: { Image(systemName: "gearshape") }.accessibilityLabel("הגדרות")
                }
            }
            .safeAreaInset(edge: .bottom) { addButton }
        }
        .sheet(item: $panel) { p in
            Group {
                switch p {
                case .add: AddView()
                case .results: ResultsView()
                case .mikveh: MikvehView()
                case .settings: SettingsView()
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .fullScreenCover(isPresented: $guide) {
            GuideView { seenGuide = true; guide = false }
                .environment(\.layoutDirection, .rightToLeft)
        }
        .onAppear {
            if !seenGuide { guide = true }
            else if let shot = UserDefaults.standard.string(forKey: "shot") { panel = Panel(rawValue: shot) }
        }
    }

    // MARK: לוח חודש עברי

    private var calendar: some View {
        let page = Engine.shared.month(store.state, offset: offset)
        let blanks = page.days.first?.dow ?? 0
        return VStack(spacing: 8) {
            HStack {
                Button { offset -= 1; picked = nil } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }
                    .accessibilityLabel("החודש הקודם")
                Spacer()
                Text(page.title).font(.title2.weight(.bold)).foregroundStyle(Color.ink)
                Spacer()
                Button { offset += 1; picked = nil } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 44) }
                    .accessibilityLabel("החודש הבא")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(["א׳", "ב׳", "ג׳", "ד׳", "ה׳", "ו׳", "ש׳"], id: \.self) { Text($0).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                ForEach(0..<blanks, id: \.self) { _ in Color.clear.frame(height: 48) }
                ForEach(page.days) { day in cell(day) }
            }
            // לוח של 7 עמודות: מעבר לגודל הזה המספרים נשברים. התיאור המלא נקרא ב-VoiceOver ובלחיצה
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            if let day = picked {
                Text(describe(day)).font(.subheadline).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
            }
            legend
        }
        .padding(12)
        .background(Color.shell, in: RoundedRectangle(cornerRadius: 24))
    }

    private func cell(_ day: DayCell) -> some View {
        let m = day.marks
        let fill: Color = m.contains("see") ? .rose : m.contains("tevila") ? .water : m.contains("onah") || m.contains("doubt") ? .amber
            : m.contains("hefsek") || m.contains("clean") ? Color.sage.opacity(0.22) : .clear
        return Button { picked = day } label: {
            VStack(spacing: 1) {
                Text(day.heb).font(.body.weight(day.today ? .heavy : .regular))
                Text(day.greg).font(.system(size: 9)).opacity(0.7)
            }
            .foregroundStyle(m.contains("see") ? Color.white : day.shabbat || day.chag ? Color.sageText : Color.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(fill, in: Circle())
            .overlay { if day.today { Circle().stroke(Color.sageText, lineWidth: 2) } }
            .overlay(alignment: .top) { if m.contains("tevila") { Image(systemName: "drop.fill").font(.system(size: 8)).foregroundStyle(Color.sageText) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(describe(day))
    }

    private func describe(_ day: DayCell) -> String {
        let names = ["see": "ראייה", "onah": "עונת פרישה", "doubt": "עונה בספק", "hefsek": "הפסק טהרה", "clean": "יום נקי", "tevila": "ליל טבילה (מהערב)"]
        var parts = ["\(day.heb) · \(day.greg)"]
        if !day.holiday.isEmpty { parts.append(day.holiday) }
        parts += day.marks.compactMap { names[$0] }
        return parts.joined(separator: " · ")
    }

    private var legend: some View {
        HStack(spacing: 12) {
            dot(.rose, "ראייה"); dot(.amber, "פרישה"); dot(Color.sage.opacity(0.35), "נקיים"); dot(.water, "טבילה")
        }
        .font(.caption).foregroundStyle(.secondary).padding(.top, 4)
    }

    private func dot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) { Circle().fill(color).frame(width: 10, height: 10); Text(text) }
    }

    // MARK: מה בהמשך

    @ViewBuilder private var nextCards: some View {
        if store.state.sightings.isEmpty {
            card(title: "עוד אין ראיות", text: "רושמים את הראייה האחרונה, ואם אפשר גם את שתיים-שלוש שלפניה.", icon: "drop") { panel = .add }
        } else {
            let next = store.report.onot.first { !$0.past }
            card(title: next.map { "הפרישה הקרובה: \($0.label)" } ?? "העונות והרשומות",
                 text: next?.when ?? "כל העונות, ההסברים והראיות שנרשמו.", icon: "calendar.badge.clock") { panel = .results }
            if let m = store.report.mikveh {
                card(title: "טבילה: \(m.tevila)", text: "הפסק טהרה: \(m.hefsek)", icon: "water.waves") { panel = .mikveh }
            }
        }
    }

    private func card(title: String, text: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon).font(.title2).foregroundStyle(Color.sageText).frame(width: 30)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(text).font(.subheadline).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.ink)
            .padding(16)
            .background(Color.shell, in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }

    private var addButton: some View {
        Button { panel = store.state.preset == nil ? .settings : .add } label: {
            Label("לרשום ראייה", systemImage: "drop.fill")
                .font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(.white)
                .background(Color.sage, in: Capsule())
                .background { if store.state.sightings.isEmpty { Ripples(color: .sage).scaleEffect(x: 2.6, y: 1.6) } }
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
    }
}
