// CosechiOsApp.swift
import SwiftUI
import UserNotifications
import CoreData

/// Pestañas principales de la barra inferior (MainMenuView).
enum MainTab: Hashable {
    case dashboard, myCrops, explore, tasks, profile
}

final class AppState: ObservableObject {
    @Published var selectedTab: MainTab = .dashboard
    @Published var currentUserID: UUID?
    @Published var isAuthenticated: Bool = false
    @Published var appLanguage: String = UserDefaults.standard.string(forKey: "appLanguage") ?? "es" {
        didSet { UserDefaults.standard.set(appLanguage, forKey: "appLanguage") }
    }

    /// Abre la sesión de una cuenta y la recuerda para el próximo arranque.
    /// `rescheduleNotifications`: true al iniciar sesión con contraseña (recupera los recordatorios que
    /// el cierre de sesión canceló); false al restaurar una sesión recordada, para no borrar pospuestas.
    func signIn(userID: UUID, context: NSManagedObjectContext, rescheduleNotifications: Bool) {
        currentUserID = userID
        isAuthenticated = true
        SessionStore.save(userID)
        // Con sesión abierta ya tiene sentido pedir permiso (iOS solo pregunta la primera vez).
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, error in
            if let error = error { print("❌ Error en permisos de notificaciones: \(error.localizedDescription)") }
        }
        guard rescheduleNotifications else { return }
        let fr: NSFetchRequest<User> = User.fetchRequest()
        fr.predicate = NSPredicate(format: "userID == %@", userID as CVarArg)
        fr.fetchLimit = 1
        if let user = try? context.fetch(fr).first {
            NotificationHelper.rescheduleAll(forUser: user, context: context)
        }
    }

    /// Cierra la sesión: olvida la cuenta y cancela sus notificaciones para que no lleguen a quien
    /// use el dispositivo después.
    func signOut() {
        NotificationHelper.cancelAllNotifications()
        SessionStore.clear()
        isAuthenticated = false
        currentUserID = nil
        selectedTab = .dashboard
    }

    /// Reabre la sesión recordada si esa cuenta sigue existiendo. Devuelve `true` si la restauró.
    @discardableResult
    func restoreSession(context: NSManagedObjectContext) -> Bool {
        guard let uid = SessionStore.load() else { return false }
        let fr: NSFetchRequest<User> = User.fetchRequest()
        fr.predicate = NSPredicate(format: "userID == %@", uid as CVarArg)
        fr.fetchLimit = 1
        guard let exists = try? context.count(for: fr), exists > 0 else {
            SessionStore.clear()
            return false
        }
        signIn(userID: uid, context: context, rescheduleNotifications: false)
        return true
    }
}

@main
struct CosechiOsApp: App {
    let persistenceController = PersistenceController.shared
    @StateObject private var appState = AppState()
    @StateObject private var theme = AeroTheme(variant: .soft) // theme raíz

    init() {
        NotificationManager.shared.configure()

        if UserDefaults.standard.string(forKey: "appLanguage") == nil {
            UserDefaults.standard.set("es", forKey: "appLanguage")
        }

        // Seeds no destructivo (background)
        let ctx = persistenceController.container.viewContext
        ctx.perform {
            SeedData.populateIfNeeded(context: ctx)
        }
        // El permiso de notificaciones se pide al iniciar sesión (AppState.signIn), no antes de tener cuenta.
    }

    var body: some Scene {
        WindowGroup {
            // AppRootView será el contenedor que aplica el frutiger background desde su body,
            // y recibirá el theme y appState desde aquí (antes de construir la vista).
            AppRootView()
                .environmentObject(theme)      // inyecta theme ANTES de que AppRootView se evalúe
                .environmentObject(appState)   // inyecta appState
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .environment(\.locale, Locale(identifier: appState.appLanguage))
                // Claro/oscuro: nil sigue al sistema; "Light"/"Dark" lo fuerza (Perfil > Tema).
                .preferredColorScheme(theme.preferredColorScheme)
        }
    }

}

// Root wrapper view: aplica el background (FRUTIGER) asegurándose que theme ya esté disponible.
struct AppRootView: View {
    @EnvironmentObject var theme: AeroTheme
    @EnvironmentObject var appState: AppState
    @Environment(\.managedObjectContext) var viewContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var showStoreResetNotice = UserDefaults.standard.bool(forKey: StoreBackup.noticeKey)

    /// Abre Tareas si un aviso fue tocado y ya hay sesión; si no, queda pendiente hasta restaurarla.
    private func openPendingTasksIfPossible() {
        guard NotificationManager.pendingOpenTasks, appState.isAuthenticated else { return }
        NotificationManager.pendingOpenTasks = false
        appState.selectedTab = .tasks
    }

    var body: some View {
        // AchievementUIContainer es tu contenedor global (notificaciones/confetti)
        AchievementUIContainer {
            LoadingView()
                .environmentObject(appState)
                .environmentObject(theme)
                .environment(\.managedObjectContext, viewContext)
        }
        // Aplico el background AQUÍ dentro del body: theme ya está disponible en este punto.
        .frutigerAeroBackground()
        .onChange(of: scenePhase) { phase in
            // Lo que llegó con la app cerrada o en segundo plano pasa al historial de notificaciones.
            if phase == .active { NotificationLogHelper.syncDelivered(context: viewContext) }
        }
        // Al abrir una cuenta se aplican su tema e idioma guardados (antes solo se cargaban al abrir Perfil,
        // y la cuenta B heredaba el tema de la A).
        .onReceive(NotificationCenter.default.publisher(for: .openTasksFromNotification)) { _ in
            openPendingTasksIfPossible()
        }
        .onChange(of: appState.isAuthenticated) { _, _ in
            openPendingTasksIfPossible()
        }
        .onChange(of: appState.currentUserID) { _, uid in
            guard let uid = uid,
                  let cfg = ConfigHelper.getOrCreateConfig(for: uid, context: viewContext) else { return }
            theme.mode = cfg.theme ?? "Auto"
            if let lang = cfg.language, !lang.isEmpty, lang != appState.appLanguage {
                appState.appLanguage = lang
            }
        }
        .alert(LocalizedStringKey("store_reset_title"), isPresented: $showStoreResetNotice) {
            Button("OK") { UserDefaults.standard.set(false, forKey: StoreBackup.noticeKey) }
        } message: {
            Text("store_reset_message")
        }
        
        // 👇 Overlay de logros y confetti
        AchievementOverlayView()
    }
}
