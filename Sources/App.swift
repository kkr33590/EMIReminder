import SwiftUI
import SwiftData
import UserNotifications
import CoreText
import LocalAuthentication

@main
struct EMIReminderApp: App {
    init() {
        if let url = Bundle.main.url(forResource: "ProductSans-BoldItalic", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        if let title = UIFont(name: "ProductSans-BoldItalic", size: 18),
           let large = UIFont(name: "ProductSans-BoldItalic", size: 34),
           let tab = UIFont(name: "ProductSans-BoldItalic", size: 11) {
            UINavigationBar.appearance().titleTextAttributes = [.font: title]
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: large]
            UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .normal)
        }
    }

    var body: some Scene {
        WindowGroup { RootView().environment(\.font, .brand(17)).preferredColorScheme(.dark).dynamicTypeSize(.xSmall).foregroundStyle(Color.ink).tint(.violet) }
            .modelContainer(for: EMI.self)
    }
}

extension Color {
    static let matte = Color(red: 0.020, green: 0.020, blue: 0.035)
    static let card = Color(red: 0.075, green: 0.070, blue: 0.105)
    static let hero = Color(red: 0.100, green: 0.070, blue: 0.220)
    static let violet = Color(red: 0.620, green: 0.360, blue: 1.000)
    static let neonCyan = Color(red: 0.10, green: 0.92, blue: 1.00)
    static let mint = Color(red: 0.150, green: 1.000, blue: 0.650)
    static let coral = Color(red: 1.000, green: 0.250, blue: 0.450)
    static let ink = Color(red: 0.925, green: 0.925, blue: 0.960)
}

extension Font {
    static func brand(_ size: CGFloat) -> Font { .custom("ProductSans-BoldItalic", size: size * 0.86) }
}

enum LoanType: String, CaseIterable, Identifiable {
    case personal, creditCard, home, vehicle, gold, education, others
    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal: "Personal Loan"
        case .creditCard: "Credit Card"
        case .home: "Home Loan"
        case .vehicle: "Vehicle Loan"
        case .gold: "Gold Loan"
        case .education: "Education Loan"
        case .others: "Other Loan"
        }
    }

    var icon: String {
        switch self {
        case .personal: "building.columns.fill"
        case .creditCard: "creditcard.fill"
        case .home: "house.fill"
        case .vehicle: "car.fill"
        case .gold: "medal.fill"
        case .education: "graduationcap.fill"
        case .others: "square.grid.2x2.fill"
        }
    }

    var tint: Color {
        switch self {
        case .personal: .violet
        case .creditCard: Color(red: 0.95, green: 0.35, blue: 0.55)
        case .home: .neonCyan
        case .vehicle: Color(red: 1.0, green: 0.60, blue: 0.30)
        case .gold: Color(red: 0.90, green: 0.75, blue: 0.40)
        case .education: Color(red: 0.30, green: 0.80, blue: 0.90)
        case .others: Color(red: 0.60, green: 0.60, blue: 0.72)
        }
    }
}

@Model
final class EMI {
    var name: String
    var amount: Double
    var firstDue: Date
    var months: Int
    var paid: [Int]
    var type: String = "personal"
    var bank: String = ""
    var last4: String = ""
    var limit: Double = 0
    var remind: Bool = true
    @Attribute(.externalStorage) var cardImage: Data?

    var kind: LoanType { LoanType(rawValue: type) ?? .personal }

    init(name: String, amount: Double, firstDue: Date, months: Int, alreadyPaid: Int,
         type: LoanType = .personal, bank: String = "", last4: String = "", limit: Double = 0) {
        self.type = type.rawValue
        self.bank = bank
        self.last4 = last4
        self.limit = limit
        self.name = name
        self.amount = amount
        self.firstDue = firstDue
        self.months = months
        self.paid = Array(0..<min(alreadyPaid, months))
    }

    // Calendar clamps 31st to the month's last day automatically
    func dueDate(_ index: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: index, to: firstDue) ?? firstDue
    }

    var nextIndex: Int? { (0..<months).first { !paid.contains($0) } }

    var isOverdue: Bool {
        guard let i = nextIndex else { return false }
        return dueDate(i) < Calendar.current.startOfDay(for: .now)
    }
}

enum Reminders {
    static func reschedule(_ emis: [EMI]) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
        }
        center.removeAllPendingNotificationRequests()
        let d = UserDefaults.standard
        func on(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }
        let minutes = d.object(forKey: "reminderMinutes") as? Int ?? 540
        if !on("notifications", true) { return }
        var offsets: [Int] = []
        if on("remind7", false) { offsets.append(7) }
        if on("remind3", true) { offsets.append(3) }
        if on("remind1", false) { offsets.append(1) }
        if on("remind0", true) { offsets.append(0) }
        let calendar = Calendar.current
        var items: [(Date, String)] = []
        for emi in emis where emi.remind {
            for i in 0..<emi.months where !emi.paid.contains(i) {
                for before in offsets {
                    guard let day = calendar.date(byAdding: .day, value: -before, to: emi.dueDate(i)),
                          let time = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                          time > .now else { continue }
                    let when = before == 0 ? "is due today" : before == 1 ? "is due tomorrow" : "is due in \(before) days"
                    items.append((time, "\(emi.name): ₹\(Int(emi.amount)) \(when)"))
                }
            }
        }
        // iOS keeps at most 64 pending notifications
        for (date, text) in items.sorted(by: { $0.0 < $1.0 }).prefix(64) {
            let content = UNMutableNotificationContent()
            content.title = "EMI Reminder"
            content.body = text
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger))
        }
    }
}

enum Auth {
    static func check(_ reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
