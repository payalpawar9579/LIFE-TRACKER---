import SwiftUI

@main
struct LifeTrackerApp: App {
    @StateObject private var store = AppStore()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

// MARK: - Models
struct NoteItem: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var content: String
    var createdAt: Date
    var updatedAt: Date
    
    init(id: UUID = UUID(), title: String, content: String, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.content = content
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct HabitItem: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var details: String
    var streak: Int
    var totalCompletions: Int
    var lastCompletedDate: Date?
    var createdAt: Date
    
    init(id: UUID = UUID(), name: String, details: String, streak: Int = 0, totalCompletions: Int = 0, lastCompletedDate: Date? = nil, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.details = details
        self.streak = streak
        self.totalCompletions = totalCompletions
        self.lastCompletedDate = lastCompletedDate
        self.createdAt = createdAt
    }
}

struct DietEntry: Identifiable, Codable, Hashable {
    let id: UUID
    var mealType: String
    var foodName: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fats: Double
    var waterML: Int
    var notes: String
    var entryDate: Date
    
    init(id: UUID = UUID(), mealType: String, foodName: String, calories: Int, protein: Double, carbs: Double, fats: Double, waterML: Int = 0, notes: String = "", entryDate: Date = Date()) {
        self.id = id
        self.mealType = mealType
        self.foodName = foodName
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fats = fats
        self.waterML = waterML
        self.notes = notes
        self.entryDate = entryDate
    }
}

enum MoneyType: String, Codable, CaseIterable, Identifiable {
    case given = "To Give"
    case received = "To Recieve"
    case personalExpense = "Personal Expense"
    
    var id: String { rawValue }
    
    var accent: Color {
        switch self {
        case .given: return AppTheme.coral
        case .received: return AppTheme.green
        case .personalExpense: return AppTheme.orange
        }
    }
    
    var icon: String {
        switch self {
        case .given: return "arrow.up.right"
        case .received: return "arrow.down.left"
        case .personalExpense: return "creditcard"
        }
    }
}

struct MoneyEntry: Identifiable, Codable, Hashable {
    let id: UUID
    var type: MoneyType
    var personName: String
    var title: String
    var amount: Double
    var category: String
    var note: String
    var entryDate: Date
    
    init(id: UUID = UUID(), type: MoneyType, personName: String = "", title: String, amount: Double, category: String, note: String = "", entryDate: Date = Date()) {
        self.id = id
        self.type = type
        self.personName = personName
        self.title = title
        self.amount = amount
        self.category = category
        self.note = note
        self.entryDate = entryDate
    }
}

struct PersonBalance: Identifiable, Hashable {
    let id = UUID()
    let personName: String
    let totalGiven: Double
    let totalReceived: Double
    
    var netBalance: Double { totalReceived - totalGiven }
    
    var statusText: String {
        if netBalance > 0 { return "You will receive" }
        if netBalance < 0 { return "You need to give" }
        return "Settled"
    }
}

// MARK: - Store
final class AppStore: ObservableObject {
    @Published var notes: [NoteItem] = [] { didSet { save() } }
    @Published var habits: [HabitItem] = [] { didSet { save() } }
    @Published var dietEntries: [DietEntry] = [] { didSet { save() } }
    @Published var moneyEntries: [MoneyEntry] = [] { didSet { save() } }
    @Published var xp: Int = 0 { didSet { save() } }
    
    private let notesKey = "notes_key_v2"
    private let habitsKey = "habits_key_v2"
    private let dietKey = "diet_key_v2"
    private let moneyKey = "money_key_v2"
    private let xpKey = "xp_key_v2"
    
    init() {
        load()
        if notes.isEmpty && habits.isEmpty && dietEntries.isEmpty && moneyEntries.isEmpty {
            seedDemoData()
        }
    }
    
    var level: Int { max(1, xp / 100 + 1) }
    var currentLevelProgress: Int { xp % 100 }
    
    var totalExpenses: Double {
        moneyEntries.filter { $0.type == .personalExpense }.reduce(0) { $0 + $1.amount }
    }
    
    var totalGiven: Double {
        moneyEntries.filter { $0.type == .given }.reduce(0) { $0 + $1.amount }
    }
    
    var totalReceived: Double {
        moneyEntries.filter { $0.type == .received }.reduce(0) { $0 + $1.amount }
    }
    
    var balanceWithPeople: Double {
        totalReceived - totalGiven
    }
    
    var todayCalories: Int {
        dietEntries.filter { Calendar.current.isDateInToday($0.entryDate) }.reduce(0) { $0 + $1.calories }
    }
    
    var todayWater: Int {
        dietEntries.filter { Calendar.current.isDateInToday($0.entryDate) }.reduce(0) { $0 + $1.waterML }
    }
    
    var completedHabitsToday: Int {
        habits.filter {
            guard let last = $0.lastCompletedDate else { return false }
            return Calendar.current.isDateInToday(last)
        }.count
    }
    
    var personBalances: [PersonBalance] {
        let personEntries = moneyEntries.filter {
            !$0.personName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.type != .personalExpense
        }
        
        let grouped = Dictionary(grouping: personEntries) { $0.personName.trimmingCharacters(in: .whitespacesAndNewlines) }
        
        return grouped.map { person, entries in
            let given = entries.filter { $0.type == .given }.reduce(0) { $0 + $1.amount }
            let received = entries.filter { $0.type == .received }.reduce(0) { $0 + $1.amount }
            return PersonBalance(personName: person, totalGiven: given, totalReceived: received)
        }
        .sorted { $0.personName.localizedCaseInsensitiveCompare($1.personName) == .orderedAscending }
    }
    
    func addXP(_ value: Int) {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            xp += value
        }
    }
    
    func addNote(title: String, content: String) {
        notes.insert(NoteItem(title: title, content: content), at: 0)
        addXP(5)
    }
    
    func updateNote(_ note: NoteItem, title: String, content: String) {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[index].title = title
        notes[index].content = content
        notes[index].updatedAt = Date()
        addXP(2)
    }
    
    func addHabit(name: String, details: String) {
        habits.insert(HabitItem(name: name, details: details), at: 0)
        addXP(5)
    }
    
    func completeHabit(_ habit: HabitItem) {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        let today = Date()
        let calendar = Calendar.current
        
        if let lastDate = habits[index].lastCompletedDate {
            if calendar.isDateInToday(lastDate) { return }
            if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), calendar.isDate(lastDate, inSameDayAs: yesterday) {
                habits[index].streak += 1
            } else {
                habits[index].streak = 1
            }
        } else {
            habits[index].streak = 1
        }
        
        habits[index].lastCompletedDate = today
        habits[index].totalCompletions += 1
        addXP(10)
    }
    
    func addDietEntry(mealType: String, foodName: String, calories: Int, protein: Double, carbs: Double, fats: Double, waterML: Int, notes: String, entryDate: Date) {
        dietEntries.insert(DietEntry(mealType: mealType, foodName: foodName, calories: calories, protein: protein, carbs: carbs, fats: fats, waterML: waterML, notes: notes, entryDate: entryDate), at: 0)
        addXP(6)
    }
    
    func addMoneyEntry(type: MoneyType, personName: String, title: String, amount: Double, category: String, note: String, entryDate: Date) {
        let cleanPerson = type == .personalExpense ? "" : personName.trimmingCharacters(in: .whitespacesAndNewlines)
        moneyEntries.insert(MoneyEntry(type: type, personName: cleanPerson, title: title, amount: amount, category: category, note: note, entryDate: entryDate), at: 0)
        addXP(8)
    }
    
    private func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(notes) { UserDefaults.standard.set(data, forKey: notesKey) }
        if let data = try? encoder.encode(habits) { UserDefaults.standard.set(data, forKey: habitsKey) }
        if let data = try? encoder.encode(dietEntries) { UserDefaults.standard.set(data, forKey: dietKey) }
        if let data = try? encoder.encode(moneyEntries) { UserDefaults.standard.set(data, forKey: moneyKey) }
        UserDefaults.standard.set(xp, forKey: xpKey)
    }
    
    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: notesKey), let decoded = try? decoder.decode([NoteItem].self, from: data) { notes = decoded }
        if let data = UserDefaults.standard.data(forKey: habitsKey), let decoded = try? decoder.decode([HabitItem].self, from: data) { habits = decoded }
        if let data = UserDefaults.standard.data(forKey: dietKey), let decoded = try? decoder.decode([DietEntry].self, from: data) { dietEntries = decoded }
        if let data = UserDefaults.standard.data(forKey: moneyKey), let decoded = try? decoder.decode([MoneyEntry].self, from: data) { moneyEntries = decoded }
        xp = UserDefaults.standard.integer(forKey: xpKey)
    }
    
    private func seedDemoData() {
        notes = [
            NoteItem(title: "Today Focus", content: "Finish UI redesign, track meals, and update money balances.")
        ]
        habits = [
            HabitItem(name: "Water Goal", details: "Drink 2.5L of water"),
            HabitItem(name: "Walk", details: "30 minute walk")
        ]
        dietEntries = [
            DietEntry(mealType: "Breakfast", foodName: "Oats Bowl", calories: 320, protein: 14, carbs: 48, fats: 8, waterML: 400, notes: "With fruits")
        ]
        moneyEntries = [
            MoneyEntry(type: .given, personName: "Aarav", title: "Cafe bill", amount: 560, category: "Given to Person", note: "Lunch"),
            MoneyEntry(type: .received, personName: "Neha", title: "Taxi split", amount: 300, category: "Received from Person", note: "UPI"),
            MoneyEntry(type: .personalExpense, title: "Protein powder", amount: 1499, category: "Health", note: "Monthly buy")
        ]
        xp = 26
    }
}

// MARK: - Theme
struct AppTheme {
    static let bgTop = Color(hex: "DFF4FF")
    static let bgBottom = Color(hex: "F7F7F5")
    static let text = Color(hex: "10211A")
    static let subtext = Color(hex: "6E7D78")
    static let green = Color(hex: "0B5D3B")
    static let mint = Color(hex: "98F5AF")
    static let blue = Color(hex: "8EDBFF")
    static let blue2 = Color(hex: "A9B8FF")
    static let orange = Color(hex: "FFB25B")
    static let coral = Color(hex: "FF7F72")
    static let card = Color.white.opacity(0.70)
    static let cardStrong = Color.white.opacity(0.90)
    static let border = Color.white.opacity(0.55)
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}

// MARK: - Root
struct ContentView: View {
    @State private var tab = 0
    
    var body: some View {
        ZStack(alignment: .bottom) {
            DreamBackground()
                .ignoresSafeArea()
            
            Group {
                switch tab {
                case 0: DashboardView()
                case 1: NotesView()
                case 2: HabitsView()
                case 3: DietView()
                default: MoneyTrackerView()
                }
            }
            .padding(.bottom, 90)
            
            FloatingTabBar(selectedTab: $tab)
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
        }
    }
}

// MARK: - Background
struct DreamBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [AppTheme.bgTop, AppTheme.bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
            
            Circle()
                .fill(Color.white.opacity(0.55))
                .frame(width: 230)
                .blur(radius: 30)
                .offset(x: -120, y: -280)
            
            Circle()
                .fill(AppTheme.mint.opacity(0.25))
                .frame(width: 260)
                .blur(radius: 40)
                .offset(x: 120, y: -220)
            
            Circle()
                .fill(AppTheme.blue.opacity(0.25))
                .frame(width: 260)
                .blur(radius: 45)
                .offset(x: 130, y: 120)
            
            Circle()
                .fill(AppTheme.orange.opacity(0.18))
                .frame(width: 280)
                .blur(radius: 45)
                .offset(x: -140, y: 260)
            
            VStack(spacing: 0) {
                Spacer()
                HillsShape()
                    .fill(LinearGradient(colors: [Color.white.opacity(0.5), AppTheme.blue2.opacity(0.18)], startPoint: .top, endPoint: .bottom))
                    .frame(height: 240)
                    .offset(y: 56)
            }
        }
    }
}

struct HillsShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * 0.55))
        path.addCurve(to: CGPoint(x: rect.width * 0.35, y: rect.height * 0.42), control1: CGPoint(x: rect.width * 0.10, y: rect.height * 0.40), control2: CGPoint(x: rect.width * 0.20, y: rect.height * 0.68))
        path.addCurve(to: CGPoint(x: rect.width * 0.66, y: rect.height * 0.58), control1: CGPoint(x: rect.width * 0.48, y: rect.height * 0.20), control2: CGPoint(x: rect.width * 0.53, y: rect.height * 0.80))
        path.addCurve(to: CGPoint(x: rect.width, y: rect.height * 0.46), control1: CGPoint(x: rect.width * 0.80, y: rect.height * 0.30), control2: CGPoint(x: rect.width * 0.88, y: rect.height * 0.60))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

// MARK: - Dashboard
struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    @State private var showAddMoney = false
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                topBar
                heroCard
                actionRow
                statsGrid
                moneyPreview
                habitPreview
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .sheet(isPresented: $showAddMoney) {
            AddMoneyEntryView()
                .environmentObject(store)
        }
    }
    
    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(greetingText())
                    .font(.subheadline)
                    .foregroundColor(AppTheme.subtext)
                Text("Your wellness wallet")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(AppTheme.text)
            }
            Spacer()
            Button {
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.title3.weight(.bold))
                    .foregroundColor(AppTheme.text)
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .softCardOverlay(radius: 16)
        }
    }
    
    private var heroCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "1D8E6D"), Color(hex: "0B2A33")], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(height: 280)
            
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 180)
                .offset(x: 160, y: -20)
            
            Circle()
                .fill(AppTheme.mint.opacity(0.25))
                .frame(width: 120)
                .blur(radius: 5)
                .offset(x: 180, y: 20)
            
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("SIMPLIFY LIFE")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white.opacity(0.78))
                    Spacer()
                    XPBubble(xp: store.xp)
                }
                
                Spacer()
                
                Text("Track notes, meals, habits, and money in one beautiful app.")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineSpacing(1)
                    .frame(maxWidth: 500, alignment: .leading)
                
                Text("Everything you need in your pocket")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.75))
                
                HStack(spacing: 10) {
                    Capsule().fill(Color.white).frame(width: 24, height: 6)
                    Capsule().fill(Color.white.opacity(0.35)).frame(width: 8, height: 6)
                    Capsule().fill(Color.white.opacity(0.35)).frame(width: 8, height: 6)
                    Spacer()
                    Button {
                        showAddMoney = true
                    } label: {
                        Image(systemName: "arrow.up.right")
                            .font(.headline.weight(.bold))
                            .foregroundColor(.white)
                            .frame(width: 54, height: 54)
                            .background(Color.white.opacity(0.16), in: Circle())
                    }
                }
            }
            .padding(24)
            .frame(height: 280)
        }
    }
    
    private var actionRow: some View {
        HStack(spacing: 12) {
            ActionPill(title: "Add Note", systemImage: "square.and.pencil", tint: AppTheme.blue2)
            ActionPill(title: "Log Meal", systemImage: "fork.knife", tint: AppTheme.orange)
            ActionPill(title: "Add Money", systemImage: "indianrupeesign", tint: AppTheme.mint)
        }
    }
    
    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            SoftStatCard(title: "Calories", value: "\(store.todayCalories)", subtitle: "today", icon: "flame.fill", tint: AppTheme.orange)
            SoftStatCard(title: "Water", value: "\(store.todayWater) ml", subtitle: "today", icon: "drop.fill", tint: AppTheme.blue)
            SoftStatCard(title: "Habits", value: "\(store.completedHabitsToday)/\(max(store.habits.count, 1))", subtitle: "completed", icon: "checkmark.seal.fill", tint: AppTheme.green)
            SoftStatCard(title: "Balance", value: formatCurrency(store.balanceWithPeople), subtitle: "people", icon: "arrow.left.arrow.right", tint: store.balanceWithPeople >= 0 ? AppTheme.green : AppTheme.coral)
        }
    }
    
    private var moneyPreview: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Money overview")
            HStack(spacing: 12) {
                CompactMoneyCard(title: "Given", amount: store.totalGiven, tint: AppTheme.coral)
                CompactMoneyCard(title: "Received", amount: store.totalReceived, tint: AppTheme.green)
            }
            if let first = store.personBalances.first {
                PersonBalanceCard(person: first)
            }
        }
        .softPanel()
    }
    
    private var habitPreview: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Today focus")
            if let habit = store.habits.first {
                PremiumHabitCard(habit: habit)
            } else {
                Text("Create your first habit")
                    .foregroundColor(AppTheme.subtext)
            }
        }
        .softPanel()
    }
    
    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundColor(AppTheme.text)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundColor(AppTheme.subtext)
        }
    }
}

// MARK: - Notes
struct NotesView: View {
    @EnvironmentObject var store: AppStore
    @State private var showEditor = false
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    pageHeader(title: "Notes", subtitle: "Capture ideas beautifully")
                    if store.notes.isEmpty {
                        EmptyStateView(icon: "note.text", title: "No notes yet", message: "Tap the add button to create a note.", buttonTitle: "Add Note") { showEditor = true }
                    } else {
                        ForEach(store.notes) { note in
                            NavigationLink {
                                NoteEditorView(existingNote: note)
                            } label: {
                                PremiumNoteCard(note: note)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showEditor = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(AppTheme.green, in: Circle())
                    }
                }
            }
            .sheet(isPresented: $showEditor) {
                NoteEditorView(existingNote: nil)
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct PremiumNoteCard: View {
    let note: NoteItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(note.title)
                    .font(.headline.weight(.bold))
                    .foregroundColor(AppTheme.text)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .foregroundColor(AppTheme.subtext)
            }
            
            Text(note.content)
                .font(.subheadline)
                .foregroundColor(AppTheme.subtext)
                .lineLimit(3)
            
            Text(formattedDateTime(note.updatedAt))
                .font(.caption)
                .foregroundColor(AppTheme.subtext.opacity(0.8))
        }
        .padding(18)
        .softPanel()
    }
}

// MARK: - Habits
struct HabitsView: View {
    @EnvironmentObject var store: AppStore
    @State private var showAddHabit = false
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    pageHeader(title: "Habits", subtitle: "Build your daily rhythm")
                    if store.habits.isEmpty {
                        EmptyStateView(icon: "checkmark.circle", title: "No habits yet", message: "Add one small habit and grow from there.", buttonTitle: "Add Habit") { showAddHabit = true }
                    } else {
                        ForEach(store.habits) { habit in
                            PremiumHabitCard(habit: habit)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddHabit = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(AppTheme.green, in: Circle())
                    }
                }
            }
            .sheet(isPresented: $showAddHabit) {
                AddHabitView()
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct PremiumHabitCard: View {
    @EnvironmentObject var store: AppStore
    let habit: HabitItem
    
    private var isCompletedToday: Bool {
        guard let date = habit.lastCompletedDate else { return false }
        return Calendar.current.isDateInToday(date)
    }
    
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [AppTheme.orange.opacity(0.95), AppTheme.coral.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 58, height: 58)
                VStack(spacing: 2) {
                    Image(systemName: "flame.fill")
                        .foregroundColor(.white)
                    Text("\(habit.streak)")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                }
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(habit.name)
                    .font(.headline.weight(.bold))
                    .foregroundColor(AppTheme.text)
                Text(habit.details)
                    .font(.subheadline)
                    .foregroundColor(AppTheme.subtext)
                Text("Completed \(habit.totalCompletions) times")
                    .font(.caption)
                    .foregroundColor(AppTheme.subtext.opacity(0.85))
            }
            
            Spacer()
            
            Button {
                store.completeHabit(habit)
            } label: {
                Image(systemName: isCompletedToday ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(isCompletedToday ? AppTheme.green : AppTheme.subtext.opacity(0.5))
            }
        }
        .padding(16)
        .softPanel()
    }
}

// MARK: - Diet
struct DietView: View {
    @EnvironmentObject var store: AppStore
    @State private var showAddMeal = false
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    pageHeader(title: "Diet", subtitle: "Light, clean wellness layout")
                    
                    HStack(spacing: 14) {
                        NutritionRing(progress: min(Double(store.todayCalories) / 2000, 1.0), title: "Calories", value: "\(store.todayCalories)", unit: "/2000")
                        NutritionRing(progress: min(Double(store.todayWater) / 3000, 1.0), title: "Water", value: "\(store.todayWater)", unit: "ml")
                    }
                    
                    if store.dietEntries.isEmpty {
                        EmptyStateView(icon: "fork.knife", title: "No meals yet", message: "Log what you eat and drink.", buttonTitle: "Add Meal") { showAddMeal = true }
                    } else {
                        ForEach(store.dietEntries) { entry in
                            PremiumMealCard(entry: entry)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddMeal = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(AppTheme.green, in: Circle())
                    }
                }
            }
            .sheet(isPresented: $showAddMeal) {
                AddDietEntryView()
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct NutritionRing: View {
    let progress: Double
    let title: String
    let value: String
    let unit: String
    
    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.7), lineWidth: 10)
                    .frame(width: 108, height: 108)
                
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(LinearGradient(colors: [AppTheme.green, AppTheme.mint], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 108, height: 108)
                
                VStack(spacing: 2) {
                    Text(value)
                        .font(.title3.weight(.bold))
                        .foregroundColor(AppTheme.text)
                    Text(unit)
                        .font(.caption2)
                        .foregroundColor(AppTheme.subtext)
                }
            }
            
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(AppTheme.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .softPanel()
    }
}

struct PremiumMealCard: View {
    let entry: DietEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.foodName)
                        .font(.headline.weight(.bold))
                        .foregroundColor(AppTheme.text)
                    Text(entry.mealType)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(AppTheme.orange)
                }
                Spacer()
                Text("\(entry.calories) kcal")
                    .font(.headline.weight(.bold))
                    .foregroundColor(AppTheme.green)
            }
            
            HStack(spacing: 18) {
                NutrientBadge(value: entry.protein, unit: "g", name: "Protein")
                NutrientBadge(value: entry.carbs, unit: "g", name: "Carbs")
                NutrientBadge(value: entry.fats, unit: "g", name: "Fats")
                if entry.waterML > 0 {
                    NutrientBadge(value: Double(entry.waterML), unit: "ml", name: "Water")
                }
            }
            
            if !entry.notes.isEmpty {
                Text(entry.notes)
                    .font(.caption)
                    .foregroundColor(AppTheme.subtext)
            }
            
            Text(formattedDateTime(entry.entryDate))
                .font(.caption2)
                .foregroundColor(AppTheme.subtext.opacity(0.85))
        }
        .padding(18)
        .softPanel()
    }
}

struct NutrientBadge: View {
    let value: Double
    let unit: String
    let name: String
    
    var body: some View {
        VStack(spacing: 3) {
            Text("\(Int(value))")
                .font(.subheadline.weight(.bold))
                .foregroundColor(AppTheme.text)
            Text(unit)
                .font(.caption2)
                .foregroundColor(AppTheme.subtext)
            Text(name)
                .font(.caption2)
                .foregroundColor(AppTheme.subtext)
        }
    }
}

// MARK: - Money Tracker
struct MoneyTrackerView: View {
    @EnvironmentObject var store: AppStore
    @State private var showAddEntry = false
    @State private var selectedFilter: MoneyType?
    @State private var selectedPerson: String? = nil
    @State private var searchText = ""
    
    var uniquePersons: [String] {
        let names = store.moneyEntries
            .map { $0.personName.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        
        return Array(Set(names)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
    
    var filteredEntries: [MoneyEntry] {
        var entries = store.moneyEntries
        
        // Filter by transaction type
        if let selectedFilter = selectedFilter {
            entries = entries.filter { $0.type == selectedFilter }
        }
        
        // Filter by selected person
        if let selectedPerson = selectedPerson, !selectedPerson.isEmpty {
            entries = entries.filter {
                $0.personName.trimmingCharacters(in: .whitespacesAndNewlines)
                    .localizedCaseInsensitiveContains(selectedPerson)
            }
        }
        
        // Search filter
        let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSearch.isEmpty {
            entries = entries.filter {
                $0.personName.localizedCaseInsensitiveContains(trimmedSearch) ||
                $0.title.localizedCaseInsensitiveContains(trimmedSearch) ||
                $0.category.localizedCaseInsensitiveContains(trimmedSearch) ||
                $0.note.localizedCaseInsensitiveContains(trimmedSearch)
            }
        }
        
        return entries
    }
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    pageHeader(title: "Money Tracker", subtitle: "Given, received, and personal expenses")
                    moneyHero
                    searchBar
                    filterBar
                    personFilterBar
                    personSection
                    entriesSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddEntry = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(AppTheme.green, in: Circle())
                    }
                }
            }
            .sheet(isPresented: $showAddEntry) {
                AddMoneyEntryView()
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    private var moneyHero: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                FinancialCard(title: "Total Given", amount: store.totalGiven, color: AppTheme.coral)
                FinancialCard(title: "Total Received", amount: store.totalReceived, color: AppTheme.green)
            }
            HStack(spacing: 12) {
                FinancialCard(title: "Expenses", amount: store.totalExpenses, color: AppTheme.orange)
                FinancialCard(title: "Net", amount: store.balanceWithPeople, color: store.balanceWithPeople >= 0 ? AppTheme.green : AppTheme.coral)
            }
        }
    }
    
    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(AppTheme.subtext)
            TextField("Search person, title, category", text: $searchText)
                .foregroundColor(AppTheme.text)
        }
        .padding(14)
        .softPanel()
    }
    
    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                FilterChipPremium(title: "All Types", isSelected: selectedFilter == nil) {
                    selectedFilter = nil
                }
                
                ForEach(MoneyType.allCases) { type in
                    FilterChipPremium(title: type.rawValue, isSelected: selectedFilter == type) {
                        selectedFilter = type
                    }
                }
            }
        }
    }
    
    private var personFilterBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Filter by Person")
                .font(.headline.weight(.bold))
                .foregroundColor(AppTheme.text)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    PersonFilterChipPremium(
                        title: "All People",
                        isSelected: selectedPerson == nil
                    ) {
                        selectedPerson = nil
                    }
                    
                    ForEach(uniquePersons, id: \.self) { person in
                        PersonFilterChipPremium(
                            title: person,
                            isSelected: selectedPerson == person
                        ) {
                            selectedPerson = person
                        }
                    }
                }
            }
        }
    }
    
    private var personSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Person-wise balance")
                .font(.headline.weight(.bold))
                .foregroundColor(AppTheme.text)
            
            let filteredBalances = selectedPerson == nil
            ? store.personBalances
            : store.personBalances.filter {
                $0.personName.localizedCaseInsensitiveContains(selectedPerson ?? "")
            }
            
            if filteredBalances.isEmpty {
                Text("No person data yet")
                    .foregroundColor(AppTheme.subtext)
                    .padding(.vertical, 6)
            } else {
                ForEach(filteredBalances) { person in
                    PersonBalanceCard(person: person)
                }
            }
        }
    }
    
    private var entriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("All entries")
                    .font(.headline.weight(.bold))
                    .foregroundColor(AppTheme.text)
                
                Spacer()
                
                Text("\(filteredEntries.count) transaction\(filteredEntries.count == 1 ? "" : "s")")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppTheme.subtext)
            }
            
            if filteredEntries.isEmpty {
                EmptyStateView(
                    icon: "tray",
                    title: "No transactions found",
                    message: "Try another person name or add a new transaction.",
                    buttonTitle: "Add Transaction"
                ) {
                    showAddEntry = true
                }
            } else {
                ForEach(filteredEntries) { entry in
                    PremiumMoneyCard(entry: entry)
                }
            }
        }
    }
}    
    private var moneyHero: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                FinancialCard(title: "Total Given", amount: store.totalGiven, color: AppTheme.coral)
                FinancialCard(title: "Total Received", amount: store.totalReceived, color: AppTheme.green)
            }
            HStack(spacing: 12) {
                FinancialCard(title: "Expenses", amount: store.totalExpenses, color: AppTheme.orange)
                FinancialCard(title: "Net", amount: store.balanceWithPeople, color: store.balanceWithPeople >= 0 ? AppTheme.green : AppTheme.coral)
            }
        }
    }
    
    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(AppTheme.subtext)
            TextField("Search person or title", text: $searchText)
                .foregroundColor(AppTheme.text)
        }
        .padding(14)
        .softPanel()
    }
    
    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                FilterChipPremium(title: "All", isSelected: selectedFilter == nil) { selectedFilter = nil }
                ForEach(MoneyType.allCases) { type in
                    FilterChipPremium(title: type.rawValue, isSelected: selectedFilter == type) { selectedFilter = type }
                }
            }
        }
    }
    
    private var personSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Person-wise balance")
                .font(.headline.weight(.bold))
                .foregroundColor(AppTheme.text)
            
            if store.personBalances.isEmpty {
                Text("No person data yet")
                    .foregroundColor(AppTheme.subtext)
                    .padding(.vertical, 6)
            } else {
                ForEach(store.personBalances) { person in
                    PersonBalanceCard(person: person)
                }
            }
        }
    }
    
    private var entriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All entries")
                .font(.headline.weight(.bold))
                .foregroundColor(AppTheme.text)
            
            if filteredEntries.isEmpty {
                EmptyStateView(icon: "tray", title: "No transactions", message: "Add a transaction to start tracking.", buttonTitle: "Add Transaction") { showAddEntry = true }
            } else {
                ForEach(filteredEntries) { entry in
                    PremiumMoneyCard(entry: entry)
                }
            }
        }
    }
}

struct PersonBalanceCard: View {
    let person: PersonBalance
    
    private var amountColor: Color {
        if person.netBalance > 0 { return AppTheme.green }
        if person.netBalance < 0 { return AppTheme.coral }
        return AppTheme.subtext
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(person.personName)
                    .font(.headline.weight(.bold))
                    .foregroundColor(AppTheme.text)
                Spacer()
                Text(formatCurrency(abs(person.netBalance)))
                    .font(.headline.weight(.bold))
                    .foregroundColor(amountColor)
            }
            
            Text(person.statusText)
                .font(.caption.weight(.semibold))
                .foregroundColor(amountColor)
            
            HStack {
                Text("Given: \(formatCurrency(person.totalGiven))")
                Spacer()
                Text("Received: \(formatCurrency(person.totalReceived))")
            }
            .font(.caption)
            .foregroundColor(AppTheme.subtext)
        }
        .padding(16)
        .softPanel()
    }
}

struct FinancialCard: View {
    let title: String
    let amount: Double
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(AppTheme.subtext)
            Text(formatCurrency(amount))
                .font(.title3.weight(.bold))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .softPanel()
    }
}

struct FilterChipPremium: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(isSelected ? .white : AppTheme.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(isSelected ? AppTheme.green : AppTheme.cardStrong, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(isSelected ? 0 : 0.6), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
struct PersonFilterChipPremium: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(isSelected ? .white : AppTheme.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(isSelected ? AppTheme.blue2 : AppTheme.cardStrong, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(isSelected ? 0 : 0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
struct PremiumMoneyCard: View {
    let entry: MoneyEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                ZStack {
                    Circle()
                        .fill(entry.type.accent.opacity(0.15))
                        .frame(width: 46, height: 46)
                    Image(systemName: entry.type.icon)
                        .foregroundColor(entry.type.accent)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title)
                        .font(.headline.weight(.bold))
                        .foregroundColor(AppTheme.text)
                    if !entry.personName.isEmpty {
                        Text(entry.type == .given ? "Given to \(entry.personName)" : "Received from \(entry.personName)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(entry.type.accent)
                    } else {
                        Text(entry.category)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(AppTheme.subtext)
                    }
                }
                
                Spacer()
                
                Text(formatCurrency(entry.amount))
                    .font(.headline.weight(.bold))
                    .foregroundColor(entry.type.accent)
            }
            
            HStack {
                Text(entry.category)
                Spacer()
                Text(formattedDateTime(entry.entryDate))
            }
            .font(.caption)
            .foregroundColor(AppTheme.subtext)
            
            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.caption)
                    .foregroundColor(AppTheme.subtext)
            }
        }
        .padding(16)
        .softPanel()
    }
}

// MARK: - Shared widgets
struct XPBubble: View {
    let xp: Int
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "bolt.fill")
            Text("\(xp) XP")
        }
        .font(.caption.weight(.bold))
        .foregroundColor(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.14), in: Capsule())
    }
}

struct ActionPill: View {
    let title: String
    let systemImage: String
    let tint: Color
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(title)
                .lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .foregroundColor(AppTheme.text)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(AppTheme.cardStrong, in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.45), lineWidth: 1))
        .shadow(color: tint.opacity(0.12), radius: 10, y: 4)
    }
}

struct CompactMoneyCard: View {
    let title: String
    let amount: Double
    let tint: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(AppTheme.subtext)
            Text(formatCurrency(amount))
                .font(.headline.weight(.bold))
                .foregroundColor(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct SoftStatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let tint: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(tint)
                    .font(.headline)
                Spacer()
                Circle()
                    .fill(tint.opacity(0.12))
                    .frame(width: 26, height: 26)
            }
            
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundColor(AppTheme.text)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(AppTheme.text)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(AppTheme.subtext)
        }
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .padding(16)
        .softPanel()
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    let buttonTitle: String
    let action: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .regular))
                .foregroundColor(AppTheme.green)
                .frame(width: 84, height: 84)
                .background(Color.white.opacity(0.72), in: Circle())
            
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundColor(AppTheme.text)
            Text(message)
                .font(.subheadline)
                .foregroundColor(AppTheme.subtext)
                .multilineTextAlignment(.center)
            
            Button(action: action) {
                Text(buttonTitle)
                    .font(.headline.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(AppTheme.green, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .softPanel()
    }
}

struct FloatingTabBar: View {
    @Binding var selectedTab: Int
    
    private let tabs: [(String, String)] = [
        ("Home", "house.fill"),
        ("Notes", "note.text"),
        ("Habits", "checkmark.circle"),
        ("Diet", "fork.knife"),
        ("Money", "indianrupeesign.circle")
    ]
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                Button {
                    selectedTab = index
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(selectedTab == index ? AppTheme.green : Color.clear)
                                .frame(width: 42, height: 42)
                            Image(systemName: item.1)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(selectedTab == index ? .white : AppTheme.subtext)
                        }
                        Text(item.0)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(selectedTab == index ? AppTheme.text : AppTheme.subtext)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .softCardOverlay(radius: 28)
    }
}

// MARK: - Editors
struct NoteEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppStore
    let existingNote: NoteItem?
    
    @State private var title = ""
    @State private var content = ""
    
    var body: some View {
        NavigationStack {
            ZStack {
                DreamBackground().ignoresSafeArea()
                
                VStack(spacing: 14) {
                    TextField("Title", text: $title)
                        .font(.title2.weight(.bold))
                        .foregroundColor(AppTheme.text)
                        .padding(16)
                        .background(Color.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    
                    TextEditor(text: $content)
                        .frame(minHeight: 280)
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .background(Color.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .foregroundColor(AppTheme.text)
                }
                .padding(20)
            }
            .navigationTitle(existingNote == nil ? "New Note" : "Edit Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(AppTheme.green)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        if let note = existingNote {
                            store.updateNote(note, title: title, content: content)
                        } else {
                            store.addNote(title: title, content: content)
                        }
                        dismiss()
                    }
                    .foregroundColor(AppTheme.green)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let note = existingNote {
                    title = note.title
                    content = note.content
                }
            }
        }
    }
}

struct AddHabitView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppStore
    @State private var name = ""
    @State private var details = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Habit Name", text: $name)
                    TextField("Details", text: $details)
                }
            }
            .scrollContentBackground(.hidden)
            .background(DreamBackground().ignoresSafeArea())
            .navigationTitle("Add Habit")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(AppTheme.green)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        store.addHabit(name: name, details: details)
                        dismiss()
                    }
                    .foregroundColor(AppTheme.green)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct AddDietEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppStore
    
    @State private var mealType = "Breakfast"
    @State private var foodName = ""
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fats = ""
    @State private var waterML = ""
    @State private var notes = ""
    @State private var entryDate = Date()
    
    private let mealTypes = ["Breakfast", "Lunch", "Dinner", "Snack"]
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Meal Type", selection: $mealType) {
                        ForEach(mealTypes, id: \.self) { Text($0) }
                    }
                    TextField("Food Name", text: $foodName)
                    TextField("Calories", text: $calories).keyboardType(.numberPad)
                    TextField("Protein (g)", text: $protein).keyboardType(.decimalPad)
                    TextField("Carbs (g)", text: $carbs).keyboardType(.decimalPad)
                    TextField("Fats (g)", text: $fats).keyboardType(.decimalPad)
                    TextField("Water (ml)", text: $waterML).keyboardType(.numberPad)
                    DatePicker("Date & Time", selection: $entryDate)
                    TextField("Notes", text: $notes)
                }
            }
            .scrollContentBackground(.hidden)
            .background(DreamBackground().ignoresSafeArea())
            .navigationTitle("Add Meal")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(AppTheme.green)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        store.addDietEntry(
                            mealType: mealType,
                            foodName: foodName,
                            calories: Int(calories) ?? 0,
                            protein: Double(protein) ?? 0,
                            carbs: Double(carbs) ?? 0,
                            fats: Double(fats) ?? 0,
                            waterML: Int(waterML) ?? 0,
                            notes: notes,
                            entryDate: entryDate
                        )
                        dismiss()
                    }
                    .foregroundColor(AppTheme.green)
                    .disabled(foodName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct AddMoneyEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppStore
    
    @State private var type: MoneyType = .given
    @State private var personName = ""
    @State private var title = ""
    @State private var amount = ""
    @State private var category = ""
    @State private var note = ""
    @State private var entryDate = Date()
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Entry Type", selection: $type) {
                        ForEach(MoneyType.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    
                    if type != .personalExpense {
                        TextField(type == .given ? "Given To (Person Name)" : "Received From (Person Name)", text: $personName)
                    }
                    
                    TextField(type == .personalExpense ? "Expense Title" : "Reason / Title", text: $title)
                    TextField("Amount", text: $amount).keyboardType(.decimalPad)
                    TextField("Category", text: $category)
                    TextField("Note", text: $note)
                    DatePicker("Date & Time", selection: $entryDate)
                }
            }
            .scrollContentBackground(.hidden)
            .background(DreamBackground().ignoresSafeArea())
            .navigationTitle("Add Transaction")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(AppTheme.green)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        store.addMoneyEntry(
                            type: type,
                            personName: personName,
                            title: title,
                            amount: Double(amount) ?? 0,
                            category: category.isEmpty ? defaultCategory() : category,
                            note: note,
                            entryDate: entryDate
                        )
                        dismiss()
                    }
                    .foregroundColor(AppTheme.green)
                    .disabled(isSaveDisabled)
                }
            }
        }
    }
    
    private var isSaveDisabled: Bool {
        let validAmount = (Double(amount) ?? 0) > 0
        let validTitle = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let validPerson = type == .personalExpense || !personName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return !(validAmount && validTitle && validPerson)
    }
    
    private func defaultCategory() -> String {
        switch type {
        case .given: return "Given to Person"
        case .received: return "Received from Person"
        case .personalExpense: return "Personal"
        }
    }
}

// MARK: - Helpers & modifiers
@ViewBuilder
func pageHeader(title: String, subtitle: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        Text(title)
            .font(.system(size: 32, weight: .bold, design: .rounded))
            .foregroundColor(AppTheme.text)
        Text(subtitle)
            .font(.subheadline)
            .foregroundColor(AppTheme.subtext)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
}

func greetingText() -> String {
    let hour = Calendar.current.component(.hour, from: Date())
    switch hour {
    case 5..<12: return "Good morning"
    case 12..<17: return "Good afternoon"
    case 17..<22: return "Good evening"
    default: return "Hello"
    }
}

func formattedDateTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter.string(from: date)
}

func formatCurrency(_ amount: Double) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = "INR"
    formatter.currencySymbol = "₹"
    formatter.maximumFractionDigits = 0
    return formatter.string(from: NSNumber(value: amount)) ?? "₹0"
}

extension View {
    func softPanel() -> some View {
        self
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 18, x: 0, y: 10)
    }
    
    func softCardOverlay(radius: CGFloat) -> some View {
        self
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 18, x: 0, y: 10)
    }
}
