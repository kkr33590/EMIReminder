import SwiftUI
import SwiftData
import Aurora

func rupees(_ value: Double) -> String {
    value.formatted(.currency(code: "INR").precision(.fractionLength(0)))
}

func day(_ date: Date) -> String { date.formatted(.dateTime.day().month(.abbreviated).year()) }

extension ModelContext {
    func commit() {
        try? save()
        Reminders.reschedule((try? fetch(FetchDescriptor<EMI>())) ?? [])
    }
}

extension View {
    func panel() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 22))
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase

    var body: some View {
        TabView {
            HomeView().tabItem { Label("Home", systemImage: "house.fill") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .onChange(of: phase, initial: true) { context.commit() }
    }
}

struct HomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var emis: [EMI]
    @AppStorage("auroraEffects") private var aurora = true
    @State private var adding = false

    private var effects: Bool { aurora && !reduceMotion }

    // Installments in this month, plus older unpaid ones
    private var summary: (paid: Double, pending: Double) {
        var paid = 0.0, pending = 0.0
        for emi in emis {
            for i in 0..<emi.months {
                let date = emi.dueDate(i)
                let current = Calendar.current.isDate(date, equalTo: .now, toGranularity: .month)
                if emi.paid.contains(i) {
                    if current { paid += emi.amount }
                } else if current || date < .now {
                    pending += emi.amount
                }
            }
        }
        return (paid, pending)
    }

    private var sorted: [EMI] {
        emis.sorted {
            ($0.nextIndex.map($0.dueDate) ?? .distantFuture) < ($1.nextIndex.map($1.dueDate) ?? .distantFuture)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    hero
                    if emis.isEmpty {
                        Text("Tap + to add your first EMI").foregroundStyle(.secondary).padding(40)
                    }
                    ForEach(sorted) { emi in
                        NavigationLink { DetailView(emi: emi) } label: { EMICard(emi: emi) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Color.matte)
            .navigationTitle("EMI Reminder")
            .toolbar {
                Button { adding = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }
            }
            .sheet(isPresented: $adding) { EMIFormView() }
        }
    }

    @ViewBuilder private var hero: some View {
        let s = summary
        let total = s.paid + s.pending
        let card = VStack(alignment: .leading, spacing: 12) {
            Text("To pay now").font(.brand(15)).foregroundStyle(.secondary)
            Text(rupees(s.pending)).font(.brand(46))
            ProgressView(value: total > 0 ? s.paid / total : 0).tint(.mint)
            HStack {
                Text("Paid \(rupees(s.paid))")
                Spacer()
                Text("Total \(rupees(total))")
            }
            .font(.brand(13)).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.hero, in: RoundedRectangle(cornerRadius: 22))

        if effects {
            card.glow(.subtle, cornerRadius: 22)
        } else {
            card
        }
    }
}

struct EMICard: View {
    let emi: EMI

    private var status: (text: String, color: Color) {
        if emi.nextIndex == nil { return ("Closed", .mint) }
        return emi.isOverdue ? ("Overdue", .coral) : ("Upcoming", .violet)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Text(String(emi.name.prefix(1)).uppercased())
                    .font(.brand(20)).foregroundStyle(status.color)
                    .frame(width: 44, height: 44)
                    .background(status.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 3) {
                    Text(emi.name).font(.brand(18)).lineLimit(1)
                    Text(emi.nextIndex.map { "Due \(day(emi.dueDate($0)))" } ?? "Fully paid")
                        .font(.brand(12)).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(rupees(emi.amount)).font(.brand(20))
                    Text(status.text).font(.brand(12)).foregroundStyle(status.color)
                }
            }
            HStack(spacing: 10) {
                ProgressView(value: Double(emi.paid.count), total: Double(max(emi.months, 1)))
                    .tint(status.color)
                Text("\(emi.paid.count)/\(emi.months)").font(.brand(12)).foregroundStyle(.secondary)
            }
        }
        .panel()
    }
}

struct DetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let emi: EMI
    @State private var confirmDelete = false
    @State private var editing = false

    var body: some View {
        List {
            Section("Summary") {
                LabeledContent("Monthly EMI", value: rupees(emi.amount))
                LabeledContent("Paid so far", value: rupees(emi.amount * Double(emi.paid.count)))
                LabeledContent("Balance", value: rupees(emi.amount * Double(emi.months - emi.paid.count)))
                LabeledContent("Last EMI", value: day(emi.dueDate(emi.months - 1)))
            }
            .listRowBackground(Color.card)

            Section("Installments (tap to mark)") {
                ForEach(0..<emi.months, id: \.self) { i in
                    Button {
                        if emi.paid.contains(i) {
                            emi.paid.removeAll { $0 == i }
                        } else {
                            emi.paid.append(i)
                        }
                        context.commit()
                    } label: {
                        HStack {
                            Image(systemName: emi.paid.contains(i) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(emi.paid.contains(i) ? Color.mint : Color.secondary)
                            Text("\(i + 1). \(day(emi.dueDate(i)))")
                            Spacer()
                            Text(rupees(emi.amount)).foregroundStyle(.secondary)
                        }
                    }
                    .tint(.primary)
                }
            }
            .listRowBackground(Color.card)

            Button("Delete EMI", role: .destructive) { confirmDelete = true }
                .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.matte)
        .navigationTitle(emi.name)
        .toolbar { Button("Edit") { editing = true } }
        .sheet(isPresented: $editing) { EMIFormView(emi: emi) }
        .confirmationDialog("Delete this EMI?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                dismiss()
                context.delete(emi)
                context.commit()
            }
        }
    }
}

struct EMIFormView: View {
    var emi: EMI? = nil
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
                Section {
                    TextField("Loan name", text: $name)
                    TextField("Monthly EMI (₹)", value: $amount, format: .number).keyboardType(.decimalPad)
                }
                .listRowBackground(Color.card)
                Section {
                    DatePicker("First EMI date", selection: $firstDue, displayedComponents: .date)
                    Stepper("Total months: \(months)", value: $months, in: 1...360)
                    if emi == nil {
                        Stepper("Already paid: \(alreadyPaid)", value: $alreadyPaid, in: 0...months)
                    }
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle(emi == nil ? "Add EMI" : "Edit EMI")
            .onAppear {
                guard let emi else { return }
                name = emi.name
                amount = emi.amount
                firstDue = emi.firstDue
                months = emi.months
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let emi {
                            emi.name = name
                            emi.amount = amount ?? 0
                            emi.firstDue = firstDue
                            emi.months = months
                            emi.paid.removeAll { $0 >= months }
                        } else {
                            context.insert(EMI(name: name, amount: amount ?? 0, firstDue: firstDue,
                                               months: months, alreadyPaid: alreadyPaid))
                        }
                        context.commit()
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
        NavigationStack {
            Form {
                Section {
                    Toggle("Aurora Effects", isOn: $aurora)
                    LabeledContent("Custom font",
                                   value: UIFont(name: "ProductSans-BoldItalic", size: 12) == nil ? "Not loaded" : "Loaded")
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle("Settings")
        }
    }
}
