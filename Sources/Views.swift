import SwiftUI
import SwiftData
import Aurora
import UniformTypeIdentifiers
import PhotosUI

func rupees(_ value: Double) -> String {
    value.formatted(.currency(code: "INR").precision(.fractionLength(0)))
}

extension View {
    @ViewBuilder
    func glassBackground<S: Shape>(_ shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            let glass = tint.map { Glass.regular.tint($0.opacity(0.22)).interactive() } ?? Glass.regular.interactive()
            self.glassEffect(glass, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }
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
        padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.stroke, lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 14, x: 0, y: 8)
    }
}

enum AppTab { case home, reports, settings, more }

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @AppStorage("faceID") private var faceID = false
    @State private var tab = AppTab.home
    @Namespace private var tabGlow
    @State private var addKind: LoanType?
    @State private var showMenu = false
    @State private var locked = UserDefaults.standard.bool(forKey: "faceID")

    private func unlock() {
        Task { if await Auth.check("Unlock EMI Reminder") { locked = false } }
    }

    private var bar: some View {
        HStack(spacing: 0) {
            tabItem(.home, "house.fill", "Home")
            tabItem(.reports, "chart.bar.fill", "Insights")
            Button { withAnimation(.spring(duration: 0.3)) { showMenu.toggle() } } label: {
                Image(systemName: "plus").font(.title2.weight(.bold)).foregroundStyle(.white)
                    .rotationEffect(.degrees(showMenu ? 45 : 0))
                    .frame(width: 44, height: 44).glassBackground(Circle(), tint: .violet)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)
            tabItem(.settings, "gearshape.fill", "Settings")
            tabItem(.more, "ellipsis", "More")
        }
        .padding(6)
        .glassBackground(Capsule())
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.matte.opacity(0.85).ignoresSafeArea(edges: .bottom))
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
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < kinds.count - 1 { Divider().overlay(Color.soft(0.08)) }
            }
        }
        .frame(width: 236)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.stroke, lineWidth: 1))
        .padding(.bottom, 84)
        .transition(.scale(scale: 0.85, anchor: .bottom).combined(with: .opacity))
    }

    private func tabItem(_ target: AppTab, _ icon: String, _ label: String) -> some View {
        Button { withAnimation(.spring(duration: 0.35, bounce: 0.25)) { tab = target } } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.title3)
                Text(label).font(.brand(11))
            }
            .foregroundStyle(tab == target ? Color.white : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background {
                if tab == target {
                    Color.clear.glassBackground(Capsule(), tint: .violet)
                        .shadow(color: Color.violet.opacity(0.65), radius: 9)
                        .matchedGeometryEffect(id: "tabGlow", in: tabGlow)
                }
            }
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .home: HomeView(onAdd: { withAnimation(.spring(duration: 0.3)) { showMenu = true } })
                case .reports: ReportsView()
                case .settings: SettingsView()
                case .more: MoreView()
                }
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 74) }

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
    var onAdd: () -> Void = {}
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
                VStack(spacing: 8) {
                    header
                    hero
                    tiles
                    loansHeader
                    if emis.isEmpty {
                        Text("Tap + to add your first EMI").foregroundStyle(.secondary).padding(40)
                    }
                    ForEach(sorted) { emi in
                        EMICard(emi: emi)
                    }
                    Button { onAdd() } label: {
                        Label("Add New Loan", systemImage: "bolt.fill")
                    }
                    .buttonStyle(AppButtonStyle())
                }
                .padding(16)
            }
            .background(backdrop)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var tone: Color {
        let s = stats
        if s.overdue > 0 { return .coral }
        if s.month > 0 && s.paid >= s.month { return .mint }
        return .violet
    }

    private var backdrop: some View { Color.matte.ignoresSafeArea() }

    private var alerts: Int {
        emis.filter { $0.isOverdue || ($0.upcomingDate.map { $0.timeIntervalSinceNow < 3 * 86400 } ?? false) }.count
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar.badge.clock").font(.title).foregroundStyle(Color.violet)
                .frame(width: 44, height: 44)
                .background(Color.violet.opacity(0.16), in: RoundedRectangle(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 3) {
                (Text("EMI ") + Text("Reminder").foregroundStyle(Color.violet)).font(.brand(26))
                Text("Track • Pay • Stay on Track").font(EMITheme.tagline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "bell").font(.title3)
                .frame(width: 44, height: 44)
                .glassBackground(Circle())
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

    private var hero: some View {
        let s = stats
        let ratio = s.month > 0 ? s.paid / s.month : 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Total EMI this month").font(.brand(14)).foregroundStyle(.secondary)
                    Text(rupees(s.month)).font(.brand(36)).lineLimit(1).minimumScaleFactor(0.6)
                }
                Spacer()
                Image(systemName: "calendar.badge.clock").font(.system(size: 44)).foregroundStyle(Color.violet.opacity(0.85))
            }
            NeonBar(value: ratio, height: 8)
            HStack(spacing: 10) {
                chip("Paid", s.paid, "checkmark")
                chip("Pending", max(s.month - s.paid, 0), "clock")
            }
        }
        .padding(16)
        .background(LinearGradient(colors: [Color.hero, Color.heroEnd], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func chip(_ title: String, _ value: Double, _ icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.caption.weight(.bold))
                .frame(width: 26, height: 26).background(Color.violet.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.brand(11)).foregroundStyle(.secondary)
                Text(rupees(value)).font(.brand(15))
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func tile<C: View>(_ color: Color, @ViewBuilder _ content: () -> C) -> some View {
        content()
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .padding(14)
            .background(color, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var tiles: some View {
        let s = stats
        let next = emis.compactMap { e in e.upcomingDate.map { (emi: e, date: $0) } }
            .min(by: { $0.date < $1.date })
        return HStack(spacing: 10) {
            tile(Color.blueTile) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Loan balance", systemImage: "scalemass.fill").font(.brand(12)).foregroundStyle(.secondary)
                    Text(rupees(s.balance)).font(.brand(20)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(s.overdue > 0 ? "Overdue \(rupees(s.overdue))" : "No overdue")
                        .font(.brand(12)).foregroundStyle(s.overdue > 0 ? Color.coral : Color.mint)
                }
            }
            tile(Color.peachTile) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Next EMI", systemImage: "calendar").font(.brand(12)).foregroundStyle(.secondary)
                    Text(next?.emi.name ?? "None").font(.brand(16)).lineLimit(1)
                    Text(next.map { day($0.date) } ?? "-").font(.brand(12)).foregroundStyle(.secondary)
                    Text(next.map { rupees($0.emi.amount) } ?? "").font(.brand(15))
                }
            }
        }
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
    @State private var expanded = false

    private var status: (text: String, color: Color, icon: String) {
        if emi.nextIndex == nil { return ("Closed", .mint, "checkmark.seal.fill") }
        return emi.isOverdue ? ("Overdue", .coral, "exclamationmark.circle.fill") : ("Active", .mint, "checkmark.circle.fill")
    }

    var body: some View {
        VStack(spacing: 14) {
            Button { withAnimation(.spring(duration: 0.35)) { expanded.toggle() } } label: { info }
                .buttonStyle(PressStyle())
            if expanded { quick }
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

    private func miniStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.brand(11)).foregroundStyle(.secondary)
            Text(value).font(.brand(14)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var quick: some View {
        VStack(spacing: 10) {
            HStack {
                miniStat("Paid so far", rupees(emi.amount * Double(emi.paid.count)))
                miniStat("Balance", rupees(emi.amount * Double(emi.months - emi.paid.count)))
                miniStat("Left", "\(emi.months - emi.paid.count) mo")
            }
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.3), in: RoundedRectangle(cornerRadius: 14))
            NavigationLink { DetailView(emi: emi) } label: {
                Label("Open details", systemImage: "arrow.up.right").font(.brand(14))
                    .foregroundStyle(Color.neonCyan)
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .glassBackground(Capsule(), tint: .neonCyan)
            }
            .buttonStyle(.plain)
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var nextText: String {
        emi.upcomingDate.map { "Next EMI \(day($0))" } ?? "No upcoming EMI"
    }

    private var info: some View {
        VStack(spacing: 14) {
            if emi.kind == .creditCard { cardFace } else { loanHeader }
            HStack(spacing: 10) {
                NeonBar(value: Double(emi.paid.count) / Double(max(emi.months, 1)), colors: [.neonCyan, emi.kind.tint])
                Text("\(emi.paid.count)/\(emi.months)").font(.brand(12)).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }

    private var loanHeader: some View {
        HStack(spacing: 14) {
            Image(systemName: emi.kind.icon).font(.title2).foregroundStyle(Color.violet)
                .frame(width: 44, height: 44)
                .background(LinearGradient(colors: [Color.tileA, Color.tileB],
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
            if let data = emi.cardImage, let photo = UIImage(data: data) {
                Color.clear.overlay { Image(uiImage: photo).resizable().scaledToFill() }
                    .overlay(LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.7)],
                                            startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            } else {
                RoundedRectangle(cornerRadius: 20)
                    .fill(LinearGradient(colors: [Color.tileA, Color.tileB],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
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
            .foregroundStyle(emi.cardImage != nil ? Color.white : Color.ink)
        }
        .frame(height: 150)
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
                .glassBackground(Capsule(), tint: color)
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
    @State private var schedule = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                HStack(spacing: 12) {
                    tile("calendar", "Next EMI", emi.upcomingDate.map { day($0) } ?? "None")
                    tile("indianrupeesign.circle.fill", "EMI Amount", rupees(emi.amount))
                }
                progress
                HStack(spacing: 12) {
                    action(emi.nextIndex == nil ? "All paid" : "Mark as Paid", "checkmark.circle.fill", .mint) {
                        if let i = emi.nextIndex { emi.paid.append(i); context.commit() }
                    }
                    action(emi.remind ? "Reminder On" : "Reminder Off", emi.remind ? "bell.fill" : "bell.slash.fill", .violet) {
                        emi.remind.toggle()
                        context.commit()
                    }
                }
                action("Delete this loan", "trash", .coral) { confirmDelete = true }
            }
            .padding(16)
        }
        .background(Color.matte)
        .navigationTitle("Loan Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button { editing = true } label: { Image(systemName: "pencil") } }
        .sheet(isPresented: $editing) { EMIFormView(emi: emi) }
        .sheet(isPresented: $schedule) { ScheduleView(emi: emi) }
        .confirmationDialog("Delete this EMI?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                dismiss()
                context.delete(emi)
                context.commit()
            }
        }
    }

    private var header: some View {
        let tone = emi.isOverdue ? Color.coral : Color.mint
        return HStack(spacing: 14) {
            Image(systemName: emi.kind.icon).font(.title).foregroundStyle(Color.violet)
                .frame(width: 50, height: 50)
                .background(LinearGradient(colors: [Color.tileA, Color.tileB],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 20))
            VStack(alignment: .leading, spacing: 4) {
                Text(emi.name).font(.brand(22)).lineLimit(1)
                Text(emi.kind.title).font(.brand(14)).foregroundStyle(.secondary)
                Text(rupees(emi.amount)).font(.brand(28))
            }
            Spacer(minLength: 4)
            Text(emi.nextIndex == nil ? "Closed" : emi.isOverdue ? "Overdue" : "Active")
                .font(.brand(13)).foregroundStyle(tone)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(tone.opacity(0.16), in: Capsule())
        }
        .panel()
    }

    private func tile(_ icon: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.title3).foregroundStyle(Color.violet)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.brand(12)).foregroundStyle(.secondary)
                Text(value).font(.brand(15)).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .panel()
    }

    private var progress: some View {
        let ratio = Double(emi.paid.count) / Double(max(emi.months, 1))
        return HStack(spacing: 18) {
            ZStack {
                Circle().stroke(Color.soft(0.1), lineWidth: 10)
                Circle().trim(from: 0, to: ratio)
                    .stroke(LinearGradient(colors: [Color.neonCyan, Color.violet], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Color.violet.opacity(0.6), radius: 6)
                VStack(spacing: 2) {
                    Text("\(emi.paid.count)/\(emi.months)").font(.brand(22))
                    Text("Paid EMIs").font(.brand(11)).foregroundStyle(.secondary)
                }
            }
            .frame(width: 88, height: 88)
            VStack(alignment: .leading, spacing: 10) {
                Text("Balance").font(.brand(12)).foregroundStyle(.secondary)
                Text(rupees(emi.amount * Double(emi.months - emi.paid.count))).font(.brand(22))
                Button { schedule = true } label: {
                    Text("View Schedule").font(.brand(14)).foregroundStyle(Color.violet)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .glassBackground(Capsule(), tint: .violet)
                }
            }
            Spacer(minLength: 0)
        }
        .panel()
    }

    private func action(_ title: String, _ icon: String, _ color: Color, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon).font(.brand(15)).foregroundStyle(color)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .glassBackground(Capsule(), tint: color)
        }
        .buttonStyle(.plain)
    }
}

struct ScheduleView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let emi: EMI

    var body: some View {
        NavigationStack {
            List {
                ForEach(0..<emi.months, id: \.self) { i in
                    Button {
                        if emi.paid.contains(i) { emi.paid.removeAll { $0 == i } } else { emi.paid.append(i) }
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
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .background(Color.matte)
            .navigationTitle("Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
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
    @State private var photoItem: PhotosPickerItem?
    @State private var cardImage: Data?

    static func compressed(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, 900 / image.size.width)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return resized.jpegData(compressionQuality: 0.8)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(LoanType.allCases) { k in
                            Button { kind = k } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: k.icon).font(.title2)
                                    Text(k.title.replacingOccurrences(of: " Loan", with: "")).font(.brand(12))
                                }
                                .foregroundStyle(kind == k ? Color.white : k.tint)
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(kind == k ? k.tint.opacity(0.45) : k.tint.opacity(0.12),
                                            in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14)
                                    .stroke(kind == k ? k.tint : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if kind == .creditCard {
                        TextField("Bank name", text: $bank)
                        TextField("Last 4 digits", text: $last4).keyboardType(.numberPad)
                        TextField("Credit limit (₹)", value: $limit, format: .number).keyboardType(.decimalPad)
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label(cardImage == nil ? "Choose card photo" : "Change card photo", systemImage: "photo.fill")
                        }
                        if let data = cardImage, let photo = UIImage(data: data) {
                            Image(uiImage: photo).resizable().scaledToFill()
                                .frame(height: 110).clipShape(RoundedRectangle(cornerRadius: 14))
                            Button("Remove photo", role: .destructive) { cardImage = nil; photoItem = nil }
                        }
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
            .onChange(of: photoItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) {
                        cardImage = Self.compressed(data)
                    }
                }
            }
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
                cardImage = emi.cardImage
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
                            emi.cardImage = kind == .creditCard ? cardImage : nil
                            emi.paid.removeAll { $0 >= months }
                        } else {
                            let created = EMI(name: name, amount: amount ?? 0, firstDue: firstDue,
                                              months: months, alreadyPaid: alreadyPaid, type: kind, bank: bank,
                                              last4: String(last4.filter(\.isNumber).prefix(4)), limit: limit ?? 0)
                            created.cardImage = kind == .creditCard ? cardImage : nil
                            context.insert(created)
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
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(white: 0.85))
            .frame(width: 30, height: 30)
            .background(Color.soft(0.08), in: RoundedRectangle(cornerRadius: 8))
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
    @AppStorage("notifications") private var notif = true
    @AppStorage("appearance") private var appearance = "light"
    @Query private var emis: [EMI]
    @State private var exporting = false
    @State private var importing = false
    @State private var message: String?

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

    private func restore(_ result: Result<URL, Error>) {
        guard case .success(let url) = result, url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: url),
              let items = try? decoder.decode([BackupItem].self, from: data) else {
            message = "This is not a valid backup file."
            return
        }
        items.forEach { context.insert($0.makeEMI()) }
        context.commit()
        message = "Restored \(items.count) loans. They were added to your existing list."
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
                    Toggle(isOn: $notif) { row("Notifications", "bell.fill", .orange) }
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
                    Picker(selection: $appearance) {
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                        Text("System").tag("system")
                    } label: { row("Theme", "circle.lefthalf.filled", .gray) }
                    Toggle(isOn: $aurora) { row("Aurora Effects", "sparkles", .pink) }
                }
                .listRowBackground(Color.card)

                Section("Data Backup") {
                    Button { exporting = true } label: { row("Export backup", "square.and.arrow.up.fill", .blue) }
                    Button { importing = true } label: { row("Restore from backup", "square.and.arrow.down.fill", .mint) }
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
            .fileExporter(isPresented: $exporting, document: BackupFile(items: emis.map(BackupItem.init)),
                          contentType: .json, defaultFilename: "EMI-Backup") { _ in }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { restore($0) }
            .alert("Backup", isPresented: Binding(get: { message != nil }, set: { _ in message = nil })) {
                Button("OK") {}
            } message: { Text(message ?? "") }
            .onChange(of: "\(minutes)\(r7)\(r3)\(r1)\(r0)\(notif)") { context.commit() }
        }
    }
}
