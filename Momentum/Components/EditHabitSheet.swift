import SwiftUI
import SwiftData

struct EditHabitSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let habit: Habit
    
    @State private var name: String
    @State private var selectedIcon: String
    @State private var selectedColor: String
    @State private var quantityPerCompletion: String
    @State private var quantityUnit: String
    @State private var hasQuantity: Bool
    @State private var cadenceType: CadenceType
    @State private var frequency: String
    @State private var selectedDays: Set<Int>
    @State private var dayOfMonth: String
    @State private var intervalDays: String
    @State private var intervalMonths: String
    @State private var scheduledForDate: Date
    @State private var showDeleteConfirmation = false
    @State private var hasReminder: Bool
    @State private var reminderTime: Date
    @State private var notificationsAuthorized: Bool = false
    
    init(habit: Habit) {
        self.habit = habit
        _name = State(initialValue: habit.name)
        _selectedIcon = State(initialValue: habit.emoji ?? "target")
        _selectedColor = State(initialValue: habit.color)
        _quantityPerCompletion = State(initialValue: habit.quantityPerCompletion > 1 ? String(habit.quantityPerCompletion) : "")
        _quantityUnit = State(initialValue: "pages")
        _hasQuantity = State(initialValue: habit.quantityPerCompletion > 1)
        _cadenceType = State(initialValue: habit.cadenceType)
        _frequency = State(initialValue: String(habit.cadenceFrequency ?? 1))
        _selectedDays = State(initialValue: Set(habit.cadenceDays ?? []))
        _dayOfMonth = State(initialValue: String(habit.cadenceDayOfMonth ?? 1))
        _intervalDays = State(initialValue: String(habit.cadenceIntervalDays ?? 1))
        _intervalMonths = State(initialValue: String(habit.cadenceIntervalMonths ?? 1))
        _scheduledForDate = State(initialValue: habit.cadenceScheduledDate ?? Date())
        _hasReminder = State(initialValue: habit.reminderTime != nil)
        _reminderTime = State(initialValue: habit.reminderTime ?? Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date())
        _notificationsAuthorized = State(initialValue: false)
    }
    
    private let dayOptions: [(Int, String)] = [
        (0, "Sun"), (1, "Mon"), (2, "Tue"), (3, "Wed"),
        (4, "Thu"), (5, "Fri"), (6, "Sat")
    ]
    
    private let habitColors: [(String, String)] = [
        ("#818cf8", "Purple"),
        ("#f472b6", "Pink"),
        ("#34d399", "Green"),
        ("#fbbf24", "Yellow"),
        ("#fb923c", "Orange"),
        ("#60a5fa", "Blue"),
        ("#a78bfa", "Violet"),
        ("#f87171", "Red"),
        ("#22d3ee", "Cyan"),
        ("#c084fc", "Lavender"),
        ("#4ade80", "Emerald"),
        ("#facc15", "Amber"),
        ("#fb7185", "Rose"),
        ("#38bdf8", "Sky"),
        ("#e879f9", "Fuchsia"),
        ("#2dd4bf", "Teal")
    ]
    
    // Expanded icon options (same as AddHabitSheet)
    private let iconOptions: [(String, String)] = [
        // Focus & Goals
        ("target", "Target"),
        ("flag.fill", "Goal"),
        ("checkmark.circle.fill", "Complete"),
        ("trophy.fill", "Achievement"),
        ("medal.fill", "Medal"),
        ("star.fill", "Star"),
        ("flame.fill", "Streak"),
        ("bolt.fill", "Energy"),
        
        // Health & Wellness
        ("heart.fill", "Heart"),
        ("cross.case.fill", "Medical"),
        ("pills.fill", "Medicine"),
        ("bandage.fill", "First Aid"),
        ("plus.square.fill", "Health"),
        ("waveform.path.ecg", "Vitals"),
        
        // Fitness & Exercise
        ("figure.run", "Running"),
        ("figure.walk", "Walking"),
        ("figure.pool.swim", "Swimming"),
        ("bicycle", "Cycling"),
        ("dumbbell.fill", "Weights"),
        ("figure.core.training", "Core"),
        ("figure.yoga", "Yoga"),
        ("figure.mind.and.body", "Mindfulness"),
        ("figure.roll", "Rolling"),
        ("figure.highintensity.intervaltraining", "HIIT"),
        ("figure.stairs", "Stairs"),
        ("figure.jumprope", "Jump Rope"),
        ("figure.skating", "Skating"),
        ("figure.skiing.downhill", "Skiing"),
        ("figure.surfing", "Surfing"),
        ("figure.archery", "Archery"),
        ("figure.bowling", "Bowling"),
        ("figure.golf", "Golf"),
        ("figure.hiking", "Hiking"),
        
        // Mind & Learning
        ("brain.head.profile", "Brain"),
        ("book.fill", "Book"),
        ("character.book.closed", "Reading"),
        ("text.book.closed", "Textbook"),
        ("graduationcap.fill", "Learning"),
        ("studentdesk", "Study"),
        ("pencil", "Writing"),
        ("pencil.and.list.clipboard", "Notes"),
        ("doc.text.fill", "Document"),
        ("newspaper.fill", "News"),
        ("network", "Network"),
        ("globe", "Globe"),
        ("magnifyingglass", "Research"),
        ("lightbulb.fill", "Idea"),
        ("sparkles", "Creativity"),
        
        // Sleep & Rest
        ("moon.zzz.fill", "Sleep"),
        ("moon.fill", "Night"),
        ("bed.double.fill", "Bed"),
        ("powersleep", "Rest"),
        
        // Nutrition & Hydration
        ("drop.fill", "Water"),
        ("cup.and.saucer.fill", "Coffee"),
        ("mug.fill", "Tea"),
        ("fork.knife", "Meal"),
        ("carrot.fill", "Vegetables"),
        ("apple.logo", "Fruit"),
        ("leaf.fill", "Greens"),
        
        // Nature & Outdoors
        ("tree.fill", "Tree"),
        ("sun.max.fill", "Sun"),
        ("cloud.sun.fill", "Weather"),
        ("mountain.2.fill", "Mountain"),
        ("water.waves", "Ocean"),
        ("camera.fill", "Photo"),
        
        // Creativity & Hobbies
        ("music.note", "Music"),
        ("guitars.fill", "Guitar"),
        ("pianokeys", "Piano"),
        ("mic.fill", "Sing"),
        ("paintpalette.fill", "Art"),
        ("paintbrush.fill", "Paint"),
        ("photo.fill", "Photo"),
        ("film.fill", "Film"),
        ("gamecontroller.fill", "Gaming"),
        ("dice.fill", "Games"),
        ("puzzlepiece.fill", "Puzzle"),
        ("giftcard.fill", "Gift"),
        
        // Productivity & Work
        ("bell.fill", "Reminder"),
        ("clock.fill", "Time"),
        ("calendar", "Calendar"),
        ("list.bullet", "List"),
        ("checklist", "Checklist"),
        ("folder.fill", "Folder"),
        ("briefcase.fill", "Work"),
        ("desktopcomputer", "Desktop"),
        ("laptopcomputer", "Laptop"),
        ("keyboard.fill", "Type"),
        ("phone.fill", "Call"),
        ("envelope.fill", "Email"),
        ("bubble.left.and.bubble.right.fill", "Chat"),
        
        // Finance
        ("banknote.fill", "Money"),
        ("creditcard.fill", "Card"),
        ("wallet.fill", "Wallet"),
        ("chart.line.uptrend.xyaxis", "Growth"),
        ("percent", "Percent"),
        
        // Social & Relationships
        ("person.fill", "Person"),
        ("person.2.fill", "Friends"),
        ("person.3.fill", "Group"),
        ("heart.text.square.fill", "Love"),
        ("hands.sparkles.fill", "Care"),
        ("party.popper.fill", "Party"),
        
        // Pets
        ("pawprint.fill", "Pet"),
        ("fish.fill", "Fish"),
        ("tortoise.fill", "Tortoise"),
        ("hare.fill", "Rabbit"),
        
        // Home & Lifestyle
        ("house.fill", "Home"),
        ("trash.fill", "Clean"),
        ("sparkles.rectangle.stack.fill", "Organize"),
        ("key.fill", "Security"),
        ("lock.fill", "Lock"),
        ("car.fill", "Car"),
        ("fuel.fill", "Fuel"),
        
        // Spirituality
        ("hands.pray.fill", "Pray"),
        ("infinity", "Infinity"),
        ("eye.fill", "Focus"),
        ("candle.joy.full", "Candle")
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                // Name section
                Section {
                    TextField("Habit name", text: $name)
                        .font(Theme.Typography.body)
                } header: {
                    Text("Name")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Icon section
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(44), spacing: 8), count: 5), spacing: 8) {
                        ForEach(Array(iconOptions.enumerated()), id: \.offset) { index, icon in
                            Button {
                                selectedIcon = icon.0
                                Theme.Haptics.light()
                            } label: {
                                Image(systemName: icon.0)
                                    .font(.system(size: 20))
                                    .foregroundStyle(selectedIcon == icon.0 ? .white : Theme.Colors.textPrimary)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: Theme.Radii.md)
                                            .fill(selectedIcon == icon.0 ? (Color(hex: selectedColor) ?? Theme.Colors.primary) : Theme.Colors.surfaceSecondary)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Icon")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Color section
                Section {
                    HStack(spacing: 12) {
                        ForEach(habitColors, id: \.0) { color in
                            Button {
                                selectedColor = color.0
                                Theme.Haptics.light()
                            } label: {
                                Circle()
                                    .fill(Color(hex: color.0) ?? .purple)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .stroke(.white, lineWidth: selectedColor == color.0 ? 3 : 0)
                                    )
                                    .overlay(
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(.white)
                                            .opacity(selectedColor == color.0 ? 1 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Color")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Cadence section
                Section {
                    Picker("Cadence", selection: $cadenceType) {
                        ForEach(CadenceType.allCases, id: \.self) { type in
                            Text(cadenceTypeName(type)).tag(type)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    
                    cadenceConfigView
                } header: {
                    Text("Cadence")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Reminder section
                Section {
                    Toggle("Daily reminder", isOn: $hasReminder)
                        .tint(Theme.Colors.primary)
                        .onChange(of: hasReminder) { _, newValue in
                            if newValue {
                                requestNotificationAuthorization()
                            }
                        }
                    
                    if hasReminder {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .font(Theme.Typography.body)
                    }
                } header: {
                    Text("Reminder")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } footer: {
                    if hasReminder && !notificationsAuthorized {
                        Text("Enable notifications in Settings to receive reminders.")
                            .font(Theme.Typography.caption2)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                }
                
                // Quantity per completion (optional)
                Section {
                    Toggle("Track quantity", isOn: $hasQuantity)
                        .tint(Theme.Colors.primary)
                    
                    if hasQuantity {
                        HStack(spacing: 12) {
                            TextField("Amount", text: $quantityPerCompletion)
                                .font(Theme.Typography.body)
                                .keyboardType(.numberPad)
                                .frame(width: 80)
                                .textFieldStyle(.roundedBorder)
                            
                            Picker("", selection: $quantityUnit) {
                                Text("pages").tag("pages")
                                Text("minutes").tag("minutes")
                                Text("miles").tag("miles")
                                Text("steps").tag("steps")
                                Text("items").tag("items")
                            }
                            .pickerStyle(.menu)
                        }
                    }
                } header: {
                    Text("Amount per Completion")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } footer: {
                    if hasQuantity {
                        Text("Each completion will count this amount toward linked programs.")
                            .font(Theme.Typography.caption2)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                }
                
                // Delete section
                Section {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            Text("Delete Habit")
                            Spacer()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveHabit()
                    }
                    .font(Theme.Typography.headline)
                    .foregroundStyle(name.isEmpty ? Theme.Colors.textTertiary : Theme.Colors.primary)
                    .disabled(name.isEmpty)
                }
            }
            .alert("Delete Habit?", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    deleteHabit()
                }
            } message: {
                Text("This will permanently delete this habit and all its history. This action cannot be undone.")
            }
            .task {
                await NotificationService.shared.refreshAuthorizationStatus()
                notificationsAuthorized = NotificationService.shared.isAuthorized
            }
        }
    }
    
    // MARK: - Cadence Configuration View
    
    @ViewBuilder
    private var cadenceConfigView: some View {
        switch cadenceType {
        case .multiplePerDay:
            HStack {
                Text("Times per day:")
                    .font(Theme.Typography.body)
                Spacer()
                TextField("", text: $frequency)
                    .font(Theme.Typography.body)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
            }
            
        case .specificDays:
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                Text("Select days")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)
                
                HStack(spacing: Theme.Spacing.sm) {
                    ForEach(dayOptions, id: \.0) { day in
                        DayButton(
                            day: day.1,
                            isSelected: selectedDays.contains(day.0)
                        ) {
                            if selectedDays.contains(day.0) {
                                selectedDays.remove(day.0)
                            } else {
                                selectedDays.insert(day.0)
                            }
                            Theme.Haptics.light()
                        }
                    }
                }
            }
            .padding(.vertical, Theme.Spacing.sm)
            
        case .timesPerWeek:
            HStack {
                Text("Times this week:")
                    .font(Theme.Typography.body)
                Spacer()
                TextField("", text: $frequency)
                    .font(Theme.Typography.body)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
            }
            
        case .timesPerMonth:
            HStack {
                Text("Times this month:")
                    .font(Theme.Typography.body)
                Spacer()
                TextField("", text: $frequency)
                    .font(Theme.Typography.body)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
            }
            
        case .specificDate:
            HStack {
                Text("Day of month:")
                    .font(Theme.Typography.body)
                Spacer()
                TextField("", text: $dayOfMonth)
                    .font(Theme.Typography.body)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
            }
            
        case .everyNDays:
            HStack {
                Text("Every N days:")
                    .font(Theme.Typography.body)
                Spacer()
                TextField("", text: $intervalDays)
                    .font(Theme.Typography.body)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
            }
            
        case .everyNMonths:
            HStack {
                Text("Every N months:")
                    .font(Theme.Typography.body)
                Spacer()
                TextField("", text: $intervalMonths)
                    .font(Theme.Typography.body)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .textFieldStyle(.roundedBorder)
            }
            
        case .oneTime:
            DatePicker("Scheduled for", selection: $scheduledForDate, displayedComponents: .date)
                .font(Theme.Typography.body)
            
        case .daily:
            EmptyView()
        }
    }
    
    // MARK: - Helpers
    
    private func cadenceTypeName(_ type: CadenceType) -> String {
        switch type {
        case .daily:
            return "Daily"
        case .multiplePerDay:
            return "Multiple per day"
        case .specificDays:
            return "Specific days"
        case .timesPerWeek:
            return "Times per week"
        case .timesPerMonth:
            return "Times per month"
        case .specificDate:
            return "Specific date"
        case .everyNDays:
            return "Every N days"
        case .everyNMonths:
            return "Every N months"
        case .oneTime:
            return "One-time task"
        }
    }
    
    private func saveHabit() {
        habit.name = name
        habit.emoji = selectedIcon
        habit.color = selectedColor
        habit.quantityPerCompletion = hasQuantity ? (Int(quantityPerCompletion) ?? 1) : 1
        habit.cadenceType = cadenceType
        habit.cadenceFrequency = Int(frequency) ?? 1
        habit.cadenceDays = Array(selectedDays).sorted()
        habit.cadenceDayOfMonth = Int(dayOfMonth) ?? 1
        habit.cadenceIntervalDays = Int(intervalDays) ?? 1
        habit.cadenceIntervalMonths = Int(intervalMonths) ?? 1
        habit.cadenceScheduledDate = cadenceType == .oneTime ? scheduledForDate : nil
        habit.reminderTime = hasReminder ? reminderTime : nil
        
        modelContext.saveSafely(contextDescription: "edit habit")
        
        // Reschedule or cancel the daily reminder based on the new value.
        scheduleReminderIfNeeded()
        
        Theme.Haptics.success()
        dismiss()
    }
    
    private func deleteHabit() {
        NotificationService.shared.cancelHabitNotification(habit: habit)
        modelContext.delete(habit)
        modelContext.saveSafely(contextDescription: "delete habit")
        Theme.Haptics.success()
        dismiss()
    }
    
    // MARK: - Notification Authorization & Scheduling
    
    private func requestNotificationAuthorization() {
        Task {
            notificationsAuthorized = await NotificationService.shared.requestAuthorization()
        }
    }
    
    private func scheduleReminderIfNeeded() {
        if habit.reminderTime == nil {
            NotificationService.shared.cancelHabitNotification(habit: habit)
        } else if notificationsAuthorized {
            Task { try? await NotificationService.shared.scheduleHabitNotification(habit: habit) }
        } else {
            Task {
                notificationsAuthorized = await NotificationService.shared.requestAuthorization()
                if notificationsAuthorized {
                    try? await NotificationService.shared.scheduleHabitNotification(habit: habit)
                }
            }
        }
    }
}
