import SwiftUI
import SwiftData
import Charts

struct MonthStat: Identifiable {
    let id: Date
    var total = 0.0
    var paid = 0.0
    var overdue = 0.0
}

struct ReportsView: View {
    @Query private var emis: [EMI]
    @State private var range = 0

    private var months: [Date] {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.year, .month], from: .now)) ?? .now
        switch range {
        case 0: return (-3...0).compactMap { cal.date(byAdding: .month, value: $0, to: start) }
        case 1: return (-2...0).compactMap { cal.date(byAdding: .month, value: $0, to: start) }
        default:
            let year = cal.component(.year, from: .now)
            return (1...12).compactMap { cal.date(from: DateComponents(year: year, month: $0)) }
        }
    }

    private var stats: [MonthStat] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        return months.map { month in
            var s = MonthStat(id: month)
            for emi in emis {
                for i in 0..<emi.months where cal.isDate(emi.dueDate(i), equalTo: month, toGranularity: .month) {
                    s.total += emi.amount
                    if emi.paid.contains(i) { s.paid += emi.amount }
                    else if emi.dueDate(i) < today { s.overdue += emi.amount }
                }
            }
            return s
        }
    }

    var body: some View {
        let data = stats
        let paid = data.reduce(0) { $0 + $1.paid }
        let overdue = data.reduce(0) { $0 + $1.overdue }
        let pending = data.reduce(0) { $0 + $1.total } - paid - overdue

        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Range", selection: $range) {
                        Text("This Month").tag(0)
                        Text("Last 3 Months").tag(1)
                        Text("This Year").tag(2)
                    }
                    .pickerStyle(.segmented)

                    Chart(data) { s in
                        AreaMark(x: .value("Month", s.id, unit: .month), y: .value("EMI", s.total))
                            .foregroundStyle(LinearGradient(colors: [Color.violet.opacity(0.4), .clear],
                                                            startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Month", s.id, unit: .month), y: .value("EMI", s.total))
                            .foregroundStyle(Color.violet).interpolationMethod(.catmullRom)
                        PointMark(x: .value("Month", s.id, unit: .month), y: .value("EMI", s.total))
                            .foregroundStyle(Color.violet)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .month)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated))
                        }
                    }
                    .frame(height: 210)
                    .panel()

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Payment Summary").font(.brand(18))
                        HStack(spacing: 20) {
                            Chart {
                                SectorMark(angle: .value("Paid", paid), innerRadius: .ratio(0.62), angularInset: 2)
                                    .foregroundStyle(Color.mint)
                                SectorMark(angle: .value("Pending", max(pending, 0)), innerRadius: .ratio(0.62), angularInset: 2)
                                    .foregroundStyle(Color.violet)
                                SectorMark(angle: .value("Overdue", overdue), innerRadius: .ratio(0.62), angularInset: 2)
                                    .foregroundStyle(Color.coral)
                            }
                            .frame(width: 130, height: 130)
                            VStack(alignment: .leading, spacing: 12) {
                                legend("Paid", paid, .mint)
                                legend("Pending", max(pending, 0), .violet)
                                legend("Overdue", overdue, .coral)
                            }
                        }
                    }
                    .panel()
                }
                .padding(16)
            }
            .background(Color.matte)
            .navigationTitle("Reports")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func legend(_ title: String, _ value: Double, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(title).font(.brand(13)).foregroundStyle(.secondary)
            Spacer(minLength: 6)
            Text(rupees(value)).font(.brand(14))
        }
    }
}
