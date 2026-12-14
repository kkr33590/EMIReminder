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
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.07)))
    }
}

enum AppTab { case home, settings }

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @AppStorage("faceID") private var faceID = false
    @State private var tab = AppTab.home
    @State private var addKind: LoanType?
    @State private var showMenu = false
    @State private var locked = UserDefaults.standard.bool(forKey: "faceID")

    private func unlock() {
        Task { if await Auth.check("Unlock EMI Reminder") { locked = false } }
    }

    private var bar: some View {
        HStack(spacing: 16) {
            navButton(.home, "house.fill")
            Button { withAnimation(.spring(duration: 0.3)) { showMenu.toggle() } } label: {
                Image(systemName: "plus").font(.title2.weight(.bold)).foregroundStyle(Color.matte)
                    .rotationEffect(.degrees(showMenu ? 45 : 0))
                    .frame(width: 62, height: 62).background(Color.violet, in: Circle())
            }
            .buttonStyle(.plain)
            navButton(.settings, "gearshape.fill")
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.matte.ignoresSafeArea(edges: .bottom))
    }

    private var menuPanel: some View {
        let kinds = LoanType.allCases
        return VStack(spacing: 0) {
            ForEach(Array(kinds.enumerated()), id: \.element) { index, kind in
                Button {
                    withAnimation(.spring(duration: 0.3)) { showMenu = false }
                    addKind = kind
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: kind.icon).foregroundStyle(kind.tint).frame(width: 26)
                        Text("Add \(kind.title)").font(.brand(16))
                        Spacer()
                    }
                    .padding(.horizontal, 18).padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < kinds.count - 1 { Divider().overlay(Color.white.opacity(0.08)) }
            }
        }
        .frame(width: 270)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.12)))
        .padding(.bottom, 92)
        .transition(.scale(scale: 0.85, anchor: .bottom).combined(with: .opacity))
    }

    private func navButton(_ target: AppTab, _ icon: String) -> some View {
        Button { tab = target } label: {
            Image(systemName: icon).font(.title3)
                .foregroundStyle(tab == target ? Color.violet : Color.secondary)
                .frame(width: 54, height: 54)
                .background(tab == target ? Color.violet.opacity(0.18) : Color.card, in: Circle())
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .home: HomeView()
                case .settings: SettingsView()
                }
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 78) }

            if showMenu {
                Color.black.opacity(0.5).ignoresSafeArea()
                    .onTapGesture { withAnimation(.spring(duration: 0.3)) { showMenu = false } }
                    .transition(.opacity)
                menuPanel
            }
            bar
        }
        .sensoryFeedback(.selection, trigger: tab)
        .sheet(item: $addKind) { EMIFormView(initialKind: $0) }
        .overlay { if faceID && locked { LockView(unlock: unlock) } }
        .onChange(of: phase, initial: true) { _, new in
            if new == .background && faceID { locked = true }
            if new == .active {
                context.commit()
                if faceID && locked { unlock() }
            }
        }
    }
}

struct HomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var emis: [EMI]
    @AppStorage("auroraEffects") private var aurora = true

    private var effects: Bool { aurora && !reduceMotion }

    private var stats: (month: Double, paid: Double, overdue: Double, balance: Double) {
        var month = 0.0, paid = 0.0, overdue = 0.0, balance = 0.0
        let today = Calendar.current.startOfDay(for: .now)
        for emi in emis {
            for i in 0..<emi.months {
                let done = emi.paid.contains(i)
                if !done { balance += emi.amount }
                if emi.isThisMonth(i) {
                    month += emi.amount
                    if done { paid += emi.amount }
                }
                if !done && emi.dueDate(i) < today { overdue += emi.amount }
            }
        }
        return (month, paid, overdue, balance)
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
                    header
                    hero
                    loansHeader
                    if emis.isEmpty {
                        Text("Tap + to add your first EMI").foregroundStyle(.secondary).padding(40)
                    }
                    ForEach(sorted) { emi in
                        EMICard(emi: emi)
                    }
                }
                .padding(16)
            }
            .background(backdrop)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var backdrop: some View {
        ZStack {
            Color.matte
            RadialGradient(colors: [Color.violet.opacity(0.28), .clear], center: .topTrailing,
                           startRadius: 0, endRadius: 420)
        }
        .ignoresSafeArea()
    }

    private var alerts: Int {
        emis.filter { $0.isOverdue || ($0.upcomingDate.map { $0.timeIntervalSinceNow < 3 * 86400 } ?? false) }.count
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar.badge.clock").font(.title).foregroundStyle(Color.violet)
                .frame(width: 62, height: 62)
                .background(Color.violet.opacity(0.16), in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.violet.opacity(0.35)))
            VStack(alignment: .leading, spacing: 3) {
                (Text("EMI ") + Text("Reminder").foregroundStyle(Color.violet)).font(.brand(26))
                Text("Track • Pay • Stay on Track").font(.brand(13)).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "bell").font(.title3)
                .frame(width: 52, height: 52)
                .background(Color.card, in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.08)))
                .overlay(alignment: .topTrailing) {
                    if alerts > 0 {
                        Text("\(alerts)").font(.brand(11)).padding(6)
                            .background(Color.coral, in: Circle()).offset(x: 3, y: -3)
                    }
                }
        }
    }

    private var loansHeader: some View {
        HStack {
            RoundedRectangle(cornerRadius: 3).fill(Color.violet).frame(width: 5, height: 26)
            Text("My Loans").font(.brand(20))
            Spacer()
            Text("\(emis.count) Loans").font(.brand(14)).foregroundStyle(Color.violet)
        }
        .padding(.top, 6)
    }

    @ViewBuilder private var hero: some View {
        let s = stats
        let ratio = s.month > 0 ? s.paid / s.month : 0
        let card = VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Total EMI this month").font(.brand(15)).foregroundStyle(.secondary)
                    Text(rupees(s.month)).font(.brand(42)).lineLimit(1).minimumScaleFactor(0.6)
                    Capsule().fill(Color.white.opacity(0.1)).frame(height: 7)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in
                                Capsule()
                                    .fill(LinearGradient(colors: [Color.violet, Color(red: 0.4, green: 0.6, blue: 1)],
                                                         startPoint: .leading, endPoint: .trailing))
                                    .frame(width: g.size.width * ratio)
                            }
                        }
                }
                Spacer(minLength: 8)
                Image(systemName: "calendar.badge.clock").font(.system(size: 52)).foregroundStyle(Color.violet)
            }
            HStack {
                stat("Paid", s.paid, .mint, "checkmark.circle.fill")
                Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1, height: 60)
                stat("Pending", s.month - s.paid, .violet, "clock.fill")
                Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1, height: 60)
                stat("Overdue", s.overdue, .coral, "exclamationmark.circle.fill")
            }
            .padding(.vertical, 14)
            .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 18))
            HStack {
                Image(systemName: "scalemass.fill")
                Text("Total Loan Balance").foregroundStyle(.secondary)
                Spacer()
                Text(rupees(s.balance)).font(.brand(17))
            }
            .font(.brand(14))
            .padding(14)
            .background(Color.white.opacity(0.06), in: Capsule())
        }
        .padding(18)
        .background(LinearGradient(colors: [Color.hero, Color.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.violet.opacity(0.35)))

        if effects {
            card.glow(.subtle, cornerRadius: 26)
        } else {
            card
        }
    }

    private func stat(_ title: String, _ value: Double, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.title2).foregroundStyle(color)
            Text(title).font(.brand(14)).foregroundStyle(color)
            Text(rupees(value)).font(.brand(16))
        }
        .frame(maxWidth: .infinity)
    }
}

extension EMI {
    func isThisMonth(_ i: Int) -> Bool {
        Calendar.current.isDate(dueDate(i), equalTo: .now, toGranularity: .month)
    }

    var upcomingDate: Date? {
        let today = Calendar.current.startOfDay(for: .now)
        return (0..<months).first { !paid.contains($0) && dueDate($0) >= today }.map { dueDate($0) }
    }
}

struct EMICard: View {
    @Environment(\.modelContext) private var context
    let emi: EMI
    @State private var confirmDelete = false

    private var status: (text: String, color: Color, icon: String) {
        if emi.nextIndex == nil { return ("Closed", .mint, "checkmark.seal.fill") }
        return emi.isOverdue ? ("Overdue", .coral, "exclamationmark.circle.fill") : ("Active", .mint, "checkmark.circle.fill")
    }

    var body: some View {
        VStack(spacing: 14) {
            NavigationLink { DetailView(emi: emi) } label: { info }
                .buttonStyle(.plain)
            actions
        }
        .panel()
        .contextMenu {
            Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
        }
        .confirmationDialog("Delete \(emi.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(emi)
                context.commit()
            }
        }
    }

    private var nextText: String {
        emi.upcomingDate.map { "Next EMI \(day($0))" } ?? "No upcoming EMI"
    }

    private var info: some View {
        VStack(spacing: 14) {
            if emi.kind == .creditCard { cardFace } else { loanHeader }
            HStack(spacing: 10) {
                ProgressView(value: Double(emi.paid.count), total: Double(max(emi.months, 1)))
                    .tint(emi.kind.tint)
                Text("\(emi.paid.count)/\(emi.months)").font(.brand(12)).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }

    private var loanHeader: some View {
        HStack(spacing: 14) {
            Image(systemName: emi.kind.icon).font(.title2).foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .background(LinearGradient(colors: [emi.kind.tint, emi.kind.tint.opacity(0.45)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 4) {
                Text(emi.name).font(.brand(19)).lineLimit(1)
                Text(emi.kind.title).font(.brand(14)).foregroundStyle(.secondary)
                Label(nextText, systemImage: "calendar").font(.brand(12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 6) {
                Text(rupees(emi.amount)).font(.brand(21))
                Label(status.text, systemImage: status.icon).font(.brand(12)).foregroundStyle(status.color)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(status.color.opacity(0.16), in: Capsule())
            }
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
    }

    private var cardFace: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20)
                .fill(LinearGradient(colors: [emi.kind.tint.opacity(0.65), Color.matte],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            VStack(alignment: .leading) {
                HStack {
                    Text(emi.bank.isEmpty ? emi.name : emi.bank).font(.brand(17)).lineLimit(1)
                    Spacer()
                    Text(rupees(emi.amount)).font(.brand(22))
                }
                RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.85)).frame(width: 40, height: 30)
                    .padding(.top, 4)
                Spacer()
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("••••  \(emi.last4.isEmpty ? "••••" : emi.last4)").font(.brand(18))
                        Text(emi.name).font(.brand(13)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        if emi.limit > 0 { Text("Limit \(rupees(emi.limit))").font(.brand(12)).foregroundStyle(.secondary) }
                        Text(nextText).font(.brand(12)).foregroundStyle(.secondary)
                        Text(status.text).font(.brand(12)).foregroundStyle(status.color)
                    }
                }
            }
            .padding(16)
        }
        .frame(height: 190)
    }

    @ViewBuilder private var actions: some View {
        let today = Calendar.current.startOfDay(for: .now)
        let current = (0..<emi.months).first { emi.isThisMonth($0) }
        let late = (0..<emi.months).first { !emi.paid.contains($0) && emi.dueDate($0) < today }

        if let late {
            payButton("Pay overdue · \(day(emi.dueDate(late)))", late, .coral)
        }
        if let current {
            if emi.paid.contains(current) {
                Label("Paid this month", systemImage: "checkmark.circle.fill")
                    .font(.brand(15)).foregroundStyle(Color.mint)
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(Color.mint.opacity(0.14), in: Capsule())
            } else if current != late {
                payButton("Mark this month paid", current, .violet)
            }
        }
    }

    private func payButton(_ title: String, _ index: Int, _ color: Color) -> some View {
        Button {
            emi.paid.append(index)
            context.commit()
        } label: {
            Text(title).font(.brand(15)).foregroundStyle(color)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(color.opacity(0.16), in: Capsule())
        }
        .buttonStyle(.plain)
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
                LabeledContent("Type", value: emi.kind.title)
                LabeledContent("Monthly EMI", value: rupees(emi.amount))
                LabeledContent("Paid so far", value: rupees(emi.amount * Double(emi.paid.count)))
                LabeledContent("Balance", value: rupees(emi.amount * Double(emi.months - emi.paid.count)))
                LabeledContent("First EMI", value: day(emi.firstDue))
                LabeledContent("Next EMI", value: emi.upcomingDate.map { day($0) } ?? "None")
                LabeledContent("Last EMI", value: day(emi.dueDate(emi.months - 1)))
            }
            .listRowBackground(Color.card)

            Section {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete this loan", systemImage: "trash").foregroundStyle(Color.coral)
                }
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

        }
        .scrollContentBackground(.hidden)
        .background(Color.matte)
        .navigationTitle(emi.name)
        .toolbar {
            ToolbarItemGroup {
                Button { editing = true } label: { Image(systemName: "pencil") }
                Button(role: .destructive) { confirmDelete = true } label: { Image(systemName: "trash") }
                    .tint(.coral)
            }
        }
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
    var initialKind: LoanType = .personal
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amount: Double?
    @State private var firstDue = Date.now
    @State private var months = 12
    @State private var alreadyPaid = 0
    @State private var kind = LoanType.personal
    @State private var bank = ""
    @State private var last4 = ""
    @State private var limit: Double?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(LoanType.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                    }
                    if kind == .creditCard {
                        TextField("Bank name", text: $bank)
                        TextField("Last 4 digits", text: $last4).keyboardType(.numberPad)
                        TextField("Credit limit (₹)", value: $limit, format: .number).keyboardType(.decimalPad)
                    }
                }
                .listRowBackground(Color.card)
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
                guard let emi else { kind = initialKind; return }
                name = emi.name
                amount = emi.amount
                firstDue = emi.firstDue
                months = emi.months
                kind = emi.kind
                bank = emi.bank
                last4 = emi.last4
                limit = emi.limit > 0 ? emi.limit : nil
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
                            emi.type = kind.rawValue
                            emi.bank = bank
                            emi.last4 = String(last4.filter(\.isNumber).prefix(4))
                            emi.limit = limit ?? 0
                            emi.paid.removeAll { $0 >= months }
                        } else {
                            context.insert(EMI(name: name, amount: amount ?? 0, firstDue: firstDue,
                                               months: months, alreadyPaid: alreadyPaid, type: kind, bank: bank,
                                               last4: String(last4.filter(\.isNumber).prefix(4)), limit: limit ?? 0))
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

struct LockView: View {
    let unlock: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(Color.violet)
            Text("EMI Reminder is locked").font(.brand(20))
            Button("Unlock", action: unlock).buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.matte)
    }
}

struct Badge: View {
    let icon: String
    let color: Color

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("faceID") private var faceID = false
    @AppStorage("auroraEffects") private var aurora = true
    @AppStorage("reminderMinutes") private var minutes = 540
    @AppStorage("remind7") private var r7 = false
    @AppStorage("remind3") private var r3 = true
    @AppStorage("remind1") private var r1 = false
    @AppStorage("remind0") private var r0 = true

    private var timeBinding: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
        }
    }

    private var faceBinding: Binding<Bool> {
        Binding {
            faceID
        } set: { newValue in
            if newValue {
                Task { if await Auth.check("Turn on app lock") { faceID = true } }
            } else {
                faceID = false
            }
        }
    }

    private func row(_ title: String, _ icon: String, _ color: Color) -> some View {
        HStack(spacing: 12) { Badge(icon: icon, color: color); Text(title) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Security") {
                    Toggle(isOn: faceBinding) { row("Face ID / Passcode lock", "faceid", .mint) }
                }
                .listRowBackground(Color.card)

                Section {
                    DatePicker(selection: timeBinding, displayedComponents: .hourAndMinute) {
                        row("Reminder time", "clock.fill", .violet)
                    }
                    Toggle(isOn: $r7) { row("7 days before", "bell.fill", .orange) }
                    Toggle(isOn: $r3) { row("3 days before", "bell.fill", .orange) }
                    Toggle(isOn: $r1) { row("1 day before", "bell.fill", .orange) }
                    Toggle(isOn: $r0) { row("On due day", "bell.badge.fill", .coral) }
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: { row("Notification permission", "gearshape.fill", .gray) }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("iOS allows 64 scheduled reminders, so the nearest due dates are scheduled first.")
                }
                .listRowBackground(Color.card)

                Section("Appearance") {
                    Toggle(isOn: $aurora) { row("Aurora Effects", "sparkles", .pink) }
                }
                .listRowBackground(Color.card)

                Section("About") {
                    LabeledContent { Text("1.0") } label: { row("Version", "info.circle.fill", .blue) }
                    LabeledContent {
                        Text(UIFont(name: "ProductSans-BoldItalic", size: 12) == nil ? "Not loaded" : "Loaded")
                    } label: { row("Custom font", "textformat", .teal) }
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle("Settings")
            .onChange(of: "\(minutes)\(r7)\(r3)\(r1)\(r0)") { context.commit() }
        }
    }
}
