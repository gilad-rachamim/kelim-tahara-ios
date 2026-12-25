import SwiftUI

extension Color {
    static func dyn(_ light: UInt, _ dark: UInt) -> Color {
        Color(uiColor: UIColor { t in
            let h = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
        })
    }
    static let sage = dyn(0x4A7360, 0x5F8F77)
    static let sageText = dyn(0x3A5E4C, 0xAFD3BF)
    static let pearl = dyn(0xF7F5EF, 0x101714)
    static let shell = dyn(0xFFFFFF, 0x1B2621)
    static let ink = dyn(0x1F2B25, 0xEEF3EF)
    static let rose = dyn(0xA9485C, 0xE58FA2)
    static let amber = dyn(0xF3DCA8, 0x6B5524)
    static let water = dyn(0xCFE4EC, 0x23485A)
}

@main
struct TaharaApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    @AppStorage("faceLock") private var faceLock = false
    @State private var locked = UserDefaults.standard.bool(forKey: "faceLock")

    #if DEBUG
    // בדיקות UI: מתחילים ממצב נקי
    init() {
        guard ProcessInfo.processInfo.environment["UITEST_RESET"] == "1", let id = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: id)
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: dir.appendingPathComponent("luach.json"))
    }
    #endif

    var body: some Scene {
        WindowGroup {
            ZStack {
                if !locked { HomeView() }
                // כיסוי: הלוח לא נראה במסך המעבר בין אפליקציות
                if locked || phase != .active { CoverView(locked: locked, unlock: unlock) }
            }
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "he_IL"))
            .tint(.sageText)
            .onAppear { if locked { unlock() } }
            .onChange(of: phase) { _, now in
                if now == .background && faceLock { locked = true }
                if now == .active {
                    store.update { _ in }
                    if locked { unlock() }
                }
            }
        }
    }

    private func unlock() { Lock.open { ok in if ok { locked = false } } }
}

struct CoverView: View {
    let locked: Bool
    let unlock: () -> Void
    var body: some View {
        ZStack {
            Color.sage.ignoresSafeArea()
            VStack(spacing: 24) {
                Ripples().frame(width: 180, height: 180)
                if locked {
                    Button("לפתוח", action: unlock)
                        .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(Color.sage)
                        .controlSize(.large)
                }
            }
        }
    }
}

/// אדוות מים – הסימן של האפליקציה
struct Ripples: View {
    var color: Color = .white
    @State private var go = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Circle().stroke(color, lineWidth: 3)
                    .scaleEffect(still ? 0.4 + Double(i) * 0.3 : (go ? 1 : 0.2))
                    .opacity(still ? 0.6 : (go ? 0 : 0.8))
                    .animation(still ? nil : .easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(Double(i) * 0.8), value: go)
            }
        }
        .onAppear { go = true }
        .accessibilityHidden(true)
    }
}
