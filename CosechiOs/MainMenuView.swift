import SwiftUI

struct MainMenuView: View {
    @EnvironmentObject var appState: AppState

    init() {
        // 🔧 Personalizar la barra de navegación para quitar el fondo blanco
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        appearance.backgroundEffect = UIBlurEffect(style: .systemThinMaterial)
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            // Dashboard y Perfil ya incluyen su propia NavigationStack.
            DashboardView()
                .tabItem { Label("dashboard_title", image: AssetName.tabDashboard) }
                .tag(MainTab.dashboard)

            NavigationStack { MyCropsView() }
                .tabItem { Label("menu_my_crops", image: AssetName.tabMyCrops) }
                .tag(MainTab.myCrops)

            NavigationStack { ExploreCropsView() }
                .tabItem { Label("menu_explore", image: AssetName.tabExplore) }
                .tag(MainTab.explore)

            NavigationStack { TasksTabView() }
                .tabItem { Label("tab_tasks", image: AssetName.tabTasks) }
                .tag(MainTab.tasks)

            UserProfileView()
                .tabItem { Label("menu_profile", image: AssetName.tabProfile) }
                .tag(MainTab.profile)
        }
        .toolbarBackground(.regularMaterial, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        // La barra de navegación de cada pestaña es la de su propia NavigationStack;
        // se oculta la de la pila exterior (Loading/Intro) para no duplicarla.
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}

/// Pestaña "Tareas": reutiliza el calendario y la lista completa, que antes eran dos entradas del menú.
struct TasksTabView: View {
    private enum Mode: Hashable { case calendar, sowing, list }
    @State private var mode: Mode = .calendar

    var body: some View {
        Group {
            switch mode {
            case .calendar: TaskCalendarView()
            case .sowing: SowingCalendarView()
            case .list: TaskListView()
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("tab_tasks", selection: $mode) {
                Text("tasks_view_calendar").tag(Mode.calendar)
                Text("tasks_view_sowing").tag(Mode.sowing)
                Text("tasks_view_list").tag(Mode.list)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
    }
}
