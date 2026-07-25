import SwiftUI
import SwiftData

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            PathView(context: modelContext)
                .tabItem {
                    Label("Path", systemImage: "map.fill")
                }
                .tag(0)
            
            TutorChatView(context: modelContext, selectedTab: $selectedTab)
                .tabItem {
                    Label("Tutor", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(1)
            
            ProfileStatsView()
                .tabItem {
                    Label("Profile", systemImage: "person.fill")
                }
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(3)
        }
        .tint(.mathPathPrimary)
    }
}
