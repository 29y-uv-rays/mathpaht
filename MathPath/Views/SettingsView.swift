import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var apiKey: String = ""
    @State private var heartsEnabled: Bool = true
    @State private var notificationHour: Int = 19
    @State private var notificationMinute: Int = 0
    @State private var showResetAlert = false
    @State private var showSavedIndicator = false
    
    var body: some View {
        NavigationStack {
            Form {
                apiKeySection
                preferencesSection
                notificationsSection
                dangerSection
            }
            .navigationTitle("Settings")
            .onAppear {
                loadSettings()
            }
            .alert("Reset Progress?", isPresented: $showResetAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Reset", role: .destructive) { resetData() }
            } message: {
                Text("This will erase all progress, cached questions, and chat history. This cannot be undone.")
            }
            .overlay {
                if showSavedIndicator {
                    VStack {
                        Spacer()
                        Text("Saved")
                    }
                }
            }
        }
    }
    
    private var apiKeySection: some View {
        Section("NVIDIA NIM API Key") {
            SecureField("Enter API key", text: $apiKey)
                .textContentType(.password)
            Button("Save API Key") {
                saveAPIKey()
            }
            .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
    
    private var preferencesSection: some View {
        Section("Preferences") {
            Toggle("Hearts enabled", isOn: $heartsEnabled)
                .onChange(of: heartsEnabled) { _, _ in
                    savePreferences()
                }
        }
    }
    
    private var notificationsSection: some View {
        Section("Notifications") {
            HStack {
                Text("Reminder time")
                Spacer()
                DatePicker("", selection: reminderBinding, displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
        }
    }
    
    private var dangerSection: some View {
        Section("Danger Zone") {
            Button("Reset All Progress") {
                showResetAlert = true
            }
            .foregroundStyle(.red)
        }
    }
    
    private var reminderBinding: Binding<Date> {
        Binding {
            var components = DateComponents()
            components.hour = notificationHour
            components.minute = notificationMinute
            return Calendar.current.date(from: components) ?? Date()
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            notificationHour = components.hour ?? 19
            notificationMinute = components.minute ?? 0
            savePreferences()
            NotificationManager.shared.scheduleStreakReminder(hour: notificationHour, minute: notificationMinute)
        }
    }
    
    private func loadSettings() {
        apiKey = KeychainManager.getKey() ?? ""
        if let profile = try? modelContext.fetch(FetchDescriptor<UserProfile>()).first {
            heartsEnabled = profile.heartsEnabled
            notificationHour = profile.notificationHour
            notificationMinute = profile.notificationMinute
        }
    }
    
    private func saveAPIKey() {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try KeychainManager.saveKey(trimmed)
            showSaved()
        } catch {
            // ignore keychain errors in UI
        }
    }
    
    private func savePreferences() {
        if let profile = try? modelContext.fetch(FetchDescriptor<UserProfile>()).first {
            profile.heartsEnabled = heartsEnabled
            profile.notificationHour = notificationHour
            profile.notificationMinute = notificationMinute
            try? modelContext.save()
            NotificationManager.shared.scheduleStreakReminder(hour: notificationHour, minute: notificationMinute)
        }
    }
    
    private func resetData() {
        if let profile = try? modelContext.fetch(FetchDescriptor<UserProfile>()).first {
            modelContext.delete(profile)
        }
        if let streak = try? modelContext.fetch(FetchDescriptor<StreakState>()).first {
            modelContext.delete(streak)
        }
        if let attempts = try? modelContext.fetch(FetchDescriptor<LessonAttempt>()) {
            for attempt in attempts { modelContext.delete(attempt) }
        }
        if let answers = try? modelContext.fetch(FetchDescriptor<AnswerLog>()) {
            for answer in answers { modelContext.delete(answer) }
        }
        if let questions = try? modelContext.fetch(FetchDescriptor<CachedQuestion>()) {
            for question in questions { modelContext.delete(question) }
        }
        if let logs = try? modelContext.fetch(FetchDescriptor<ChatMessage>()) {
            for log in logs { modelContext.delete(log) }
        }
        if let masteries = try? modelContext.fetch(FetchDescriptor<Mastery>()) {
            for mastery in masteries { modelContext.delete(mastery) }
        }
        if let badges = try? modelContext.fetch(FetchDescriptor<Badge>()) {
            for badge in badges { modelContext.delete(badge) }
        }
        if let topics = try? modelContext.fetch(FetchDescriptor<Topic>()) {
            for topic in topics { modelContext.delete(topic) }
        }
        if let subtopics = try? modelContext.fetch(FetchDescriptor<Subtopic>()) {
            for subtopic in subtopics { modelContext.delete(subtopic) }
        }
        try? modelContext.save()
        
        do {
            try CurriculumLoader.loadCurriculumIfNeeded(context: modelContext)
        } catch {
            // Curriculum re-seed failed; app will need a relaunch
        }
        loadSettings()
    }
    
    private func showSaved() {
        withAnimation {
            showSavedIndicator = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                showSavedIndicator = false
            }
        }
    }
}
