import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var selectedTab: Tab = .habits
    
    enum Tab: String, CaseIterable {
        case habits = "Habits"
        case programs = "Programs"
        case reflect = "Reflect"
        
        var icon: String {
            switch self {
            case .habits: return "checklist"
            case .programs: return "flag.fill"
            case .reflect: return "chart.line.uptrend.xyaxis"
            }
        }
        
        var emptyIcon: String {
            switch self {
            case .habits: return "plus.circle.fill"
            case .programs: return "flag.badge.ellipsis"
            case .reflect: return "chart.bar.xaxis"
            }
        }
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Tab content
            Group {
                switch selectedTab {
                case .habits:
                    HabitsView()
                case .programs:
                    ProgramsView()
                case .reflect:
                    ReflectView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            // Custom tab bar
            TabBar(selectedTab: $selectedTab)
        }
        .ignoresSafeArea(.keyboard)
        .background(Theme.Colors.background)
    }
}

// MARK: - Tab Bar

struct TabBar: View {
    @Binding var selectedTab: ContentView.Tab
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(ContentView.Tab.allCases, id: \.self) { tab in
                TabBarButton(tab: tab, isSelected: selectedTab == tab) {
                    withAnimation(Theme.Animation.springSnappy) {
                        selectedTab = tab
                    }
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.md)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

struct TabBarButton: View {
    let tab: ContentView.Tab
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Spacing.xs) {
                Image(systemName: tab.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isSelected ? Theme.Colors.primary : Theme.Colors.textTertiary)
                    .scaleEffect(isSelected ? 1.1 : 1.0)
                
                Text(tab.rawValue)
                    .font(Theme.Typography.caption2)
                    .foregroundStyle(isSelected ? Theme.Colors.primary : Theme.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(Theme.Animation.springBouncy, value: isSelected)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Habit.self, Completion.self, Protection.self, Program.self, Milestone.self], inMemory: true)
}
