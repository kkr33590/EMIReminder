import SwiftUI
import SwiftData

struct MoreView: View {
    @Query private var emis: [EMI]

    private var upcoming: [(emi: EMI, date: Date)] {
        emis.compactMap { emi in emi.upcomingDate.map { (emi, $0) } }
            .filter { $0.date.timeIntervalSinceNow < 30 * 86400 }
            .sorted { $0.date < $1.date }
    }

    private var csv: String {
        var lines = ["Name,Type,Monthly EMI,Total months,Paid,Next EMI"]
        for emi in emis {
            let name = emi.name.replacingOccurrences(of: ",", with: " ")
            let next = emi.upcomingDate.map { day($0) } ?? "-"
            lines.append("\(name),\(emi.kind.title),\(Int(emi.amount)),\(emi.months),\(emi.paid.count),\(next)")
        }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Upcoming EMI alerts (next 30 days)") {
                    if upcoming.isEmpty { Text("Nothing due soon").foregroundStyle(.secondary) }
                    ForEach(Array(upcoming.enumerated()), id: \.offset) { pair in
                        let item = pair.element
                        HStack(spacing: 12) {
                            Badge(icon: item.emi.kind.icon, color: item.emi.kind.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.emi.name)
                                Text(day(item.date)).font(.brand(12)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(rupees(item.emi.amount))
                        }
                    }
                }
                .listRowBackground(Color.card)

                Section("Export") {
                    ShareLink(item: csv, subject: Text("EMI report")) {
                        HStack(spacing: 12) {
                            Badge(icon: "tablecells.fill", color: .mint)
                            Text("Share report as CSV")
                        }
                    }
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
