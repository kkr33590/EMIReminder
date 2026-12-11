import SwiftUI
import SwiftData
import Aurora

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \EMI.firstDue) private var emis: [EMI]
    @AppStorage("auroraEffects") private var aurora = true
    @State private var adding = false
    @State private var celebrate = false

    private var effects: Bool { aurora && !reduceMotion }

    private var pendingThisMonth: Double {
        emis.reduce(0) { total, emi in
            let count = (0..<emi.months).filter {
                !emi.paid.contains($0) &&
                (Calendar.current.isDate(emi.dueDate($0), equalTo: .now, toGranularity: .month) || emi.dueDate($0) < .now)
            }.count
            return total + Double(count) * emi.amount
        }
    }

    var body: some View {
        NavigationStack {
            List {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Pending till this month").foregroundStyle(.secondary)
                    let total = pendingThisMonth.formatted(.currency(code: "INR"))
                    if effects {
                        AuroraText(total).palette(.sunset).font(.brand(40))
                    } else {
                        Text(total).font(.brand(40))
                    }
                }
                .listRowBackground(Color.card)

                if emis.isEmpty {
                    Text("Tap + to add your first EMI").listRowBackground(Color.card)
                }

                ForEach(emis) { emi in
                    row(emi).listRowBackground(Color.card)
                }
                .onDelete { offsets in
                    offsets.forEach { context.delete(emis[$0]) }
                    try? context.save()
                    refresh()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle("EMI Reminder")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink { SettingsView() } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $adding, onDismiss: refresh) { AddView() }
        }
        .overlay {
            if celebrate && effects {
                AuroraGlow(.standard).mood(.success).ignoresSafeArea()
            }
        }
        .onChange(of: phase, initial: true) { refresh() }
    }

    private func row(_ emi: EMI) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(emi.name).font(.brand(20))
                Text(emi.amount.formatted(.currency(code: "INR")))
                if let i = emi.nextIndex {
                    Text("\(emi.isOverdue ? "Overdue" : "Next due") \(emi.dueDate(i).formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(emi.isOverdue ? Color.red : Color.secondary)
                }
                Text("\(emi.paid.count) of \(emi.months) paid").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let i = emi.nextIndex {
                Button("Mark paid") { pay(emi, i) }.buttonStyle(.bordered)
            } else {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
            }
        }
        .swipeActions(edge: .leading) {
            if !emi.paid.isEmpty {
                Button("Undo paid") {
                    emi.paid.removeLast()
                    try? context.save()
                    refresh()
                }
            }
        }
    }

    private func pay(_ emi: EMI, _ index: Int) {
        emi.paid.append(index)
        try? context.save()
        refresh()
        celebrate = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            celebrate = false
        }
    }

    private func refresh() {
        let all = (try? context.fetch(FetchDescriptor<EMI>())) ?? []
        Reminders.reschedule(all)
    }
}

struct AddView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amount: Double?
    @State private var firstDue = Date.now
    @State private var months = 12
    @State private var alreadyPaid = 0

    var body: some View {
        NavigationStack {
            Form {
                TextField("Loan name", text: $name)
                TextField("Monthly EMI (₹)", value: $amount, format: .number).keyboardType(.decimalPad)
                DatePicker("First EMI date", selection: $firstDue, displayedComponents: .date)
                Stepper("Total months: \(months)", value: $months, in: 1...360)
                Stepper("Already paid: \(alreadyPaid)", value: $alreadyPaid, in: 0...months)
            }
            .navigationTitle("Add EMI")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        context.insert(EMI(name: name, amount: amount ?? 0, firstDue: firstDue,
                                           months: months, alreadyPaid: alreadyPaid))
                        try? context.save()
                        dismiss()
                    }
                    .disabled(name.isEmpty || (amount ?? 0) <= 0)
                }
            }
        }
    }
}

struct SettingsView: View {
    @AppStorage("auroraEffects") private var aurora = true

    var body: some View {
        Form { Toggle("Aurora Effects", isOn: $aurora) }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle("Settings")
    }
}
