import SwiftUI
import SwiftData
import UserNotifications
import CoreText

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
        WindowGroup { RootView().environment(\.font, .brand(17)).preferredColorScheme(.dark).foregroundStyle(Color.ink).tint(.violet) }
            .modelContainer(for: EMI.self)
    }
}

extension Color {
    static let matte = Color(red: 0.055, green: 0.059, blue: 0.075)
    static let card = Color(red: 0.102, green: 0.106, blue: 0.133)
    static let hero = Color(red: 0.165, green: 0.145, blue: 0.290)
    static let violet = Color(red: 0.560, green: 0.520, blue: 1.000)
    static let mint = Color(red: 0.310, green: 0.840, blue: 0.675)
    static let coral = Color(red: 1.000, green: 0.420, blue: 0.450)
    static let ink = Color(red: 0.925, green: 0.925, blue: 0.960)
}

extension Font {
    static func brand(_ size: CGFloat) -> Font { .custom("ProductSans-BoldItalic", size: size) }
}

@Model
final class EMI {
    var name: String
    var amount: Double
    var firstDue: Date
    var months: Int
    var paid: [Int]

    init(name: String, amount: Double, firstDue: Date, months: Int, alreadyPaid: Int) {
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
        let calendar = Calendar.current
        var items: [(Date, String)] = []
        for emi in emis {
            for i in 0..<emi.months where !emi.paid.contains(i) {
                for before in [3, 0] {
                    guard let day = calendar.date(byAdding: .day, value: -before, to: emi.dueDate(i)),
                          let time = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day),
                          time > .now else { continue }
                    let when = before == 0 ? "is due today" : "is due in 3 days"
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
