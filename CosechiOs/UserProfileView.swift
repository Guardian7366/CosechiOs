// UserProfileView.swift
// Vista de perfil con estética Frutiger Aero - con VoiceOver accesibilidad

import SwiftUI
import CoreData
import UserNotifications
import UIKit
import UniformTypeIdentifiers

struct UserProfileView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var theme: AeroTheme

    // Datos
    @State private var user: User?
    @State private var config: Config?

    // Edición
    @State private var usernameText: String = ""
    @State private var isSaving = false

    // Imagen
    @State private var showingImagePicker = false
    @State private var imageSource: UIImagePickerController.SourceType = .photoLibrary
    @State private var pickedUIImage: UIImage? = nil
    @State private var showingEditor = false
    @State private var editedUIImage: UIImage? = nil
    @State private var imageRefreshID = UUID()
    @State private var showImageSourceOptions = false

    // UI / alerts
    @State private var showAlert = false
    @State private var showExporter = false
    @State private var exportDocument = JSONFileDocument(data: Data())
    @State private var alertMessage = ""
    @State private var showDeleteConfirm = false
    @State private var showDeleteAccountConfirm = false

    // Progress
    @State private var isUploadingImage = false

    var body: some View {
        NavigationStack {
            FrutigerAeroBackground {
                ScrollView {
                    VStack(spacing: 18) {
                        headerSection
                        usernameSection
                        achievementsSection
                        languageSection
                        notificationsSection
                        appearanceSection
                        extrasSection

                        Spacer(minLength: 32)
                    }
                    .padding()
                }
            }
            .navigationTitle(LocalizedStringKey("profile_title"))
            .toolbar {
                // 🔹 Título principal con estilo Frutiger Aero
                ToolbarItem(placement: .principal) {
                    Text(LocalizationHelper.shared.localized("profile_title"))
                        .aeroTextPrimary(theme)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.35))
                        .cornerRadius(6)
                        .shadow(color: .black.opacity(0.7), radius: 3, x: 0, y: 1)
                        .font(.headline)
                        .accessibilityHidden(true) // evita duplicación con el navigationTitle nativo
                }

                // 🔹 Botón de guardado
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: saveProfile) {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text(LocalizedStringKey("save"))
                                .aeroTextPrimary(theme)
                        }
                    }
                    .accessibilityHint(Text("profile_save_hint"))
                }
            }

            // MARK: Image picker + editor + alerts + confirmación
            .sheet(isPresented: $showingImagePicker) {
                ImagePicker(image: $pickedUIImage, sourceType: imageSource)
            }
            .onChange(of: pickedUIImage) { new in
                guard new != nil else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    showingEditor = true
                }
            }
            .fullScreenCover(isPresented: $showingEditor) {
                if let picked = pickedUIImage {
                    AvatarEditorView(image: picked) { result in
                        editedUIImage = result
                        pickedUIImage = nil
                        saveEditedImage()
                        showingEditor = false
                    }
                }
            }
            .fileExporter(isPresented: $showExporter,
                          document: exportDocument,
                          contentType: .json,
                          defaultFilename: "cosechios-datos") { _ in }
            .alert(isPresented: $showAlert) {
                Alert(
                    title: Text(LocalizedStringKey("alert_title")), // ✅ limpio
                    message: Text(alertMessage),                   // ✅ limpio
                    dismissButton: .default(Text(LocalizedStringKey("ok"))) // ✅ limpio
                )
            }
            .confirmationDialog(
                LocalizedStringKey("profile_delete_photo_confirm"),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(LocalizedStringKey("delete"), role: .destructive) {
                    user?.profilePicture = nil
                    try? viewContext.save()
                    imageRefreshID = UUID()
                }
                Button(LocalizedStringKey("cancel"), role: .cancel) {}
            }
            .confirmationDialog(
                LocalizedStringKey("profile_delete_account_confirm"),
                isPresented: $showDeleteAccountConfirm,
                titleVisibility: .visible
            ) {
                Button(LocalizedStringKey("profile_delete_account_action"), role: .destructive) {
                    deleteAccount()
                }
                Button(LocalizedStringKey("cancel"), role: .cancel) {}
            } message: {
                Text(LocalizedStringKey("profile_delete_account_message"))
            }
            .onAppear(perform: loadUserAndConfig)
        }
    }

    // MARK: - Secciones desglosadas
    private var headerSection: some View {
        GlassCard {
            HStack(spacing: 14) {
                profileAvatar
                VStack(alignment: .leading, spacing: 6) {
                    Text(user?.username ?? LocalizationHelper.shared.localized("profile_anonymous"))
                        .font(.title2).bold()
                        .aeroTextPrimary(theme)

                    Text(user?.email ?? "-")
                        .font(.caption)
                        .aeroTextSecondary(theme)

                    HStack(spacing: 8) {
                        Text(LocalizedStringKey("CosechiOs"))
                            .font(.caption2)
                            .padding(6)
                            .background(theme.mint.opacity(0.12))
                            .cornerRadius(8)
                            .aeroTextPrimary(theme)

                        if let updated = user?.updatedAt {
                            Text("\(updated, style: .date)")
                                .font(.caption2)
                                .aeroTextSecondary(theme)
                        }
                    }
                }
            }
        }
    }

    private var usernameSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizedStringKey("profile_username"))
                    .font(.caption)
                    .aeroTextSecondary(theme)

                TextField(LocalizedStringKey("profile_username"), text: $usernameText)
                    .autocapitalization(.words)
                    .disableAutocorrection(true)
                    .aeroTextField()
                    .accessibilityLabel(Text(LocalizedStringKey("profile_username")))
                    .accessibilityHint(Text("profile_username_hint"))
            }
        }
    }

    private var achievementsSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(LocalizedStringKey("profile_achievements_section"))
                    .font(.headline)
                    .aeroTextPrimary(theme)
                if let uid = user?.userID {
                    AchievementsSummaryView(userID: uid)
                        .environment(\.managedObjectContext, viewContext)

                    HStack {
                        Spacer()
                        NavigationLink(destination: AchievementsView(userID: uid).environment(\.managedObjectContext, viewContext)) {
                            Text(LocalizedStringKey("profile_achievements_view_all"))
                                .aeroTextPrimary(theme)
                        }
                        .accessibilityHint(Text("Ver todos los logros"))
                    }
                } else {
                    Text("—").aeroTextSecondary(theme)
                }
            }
        }
    }

    private var languageSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizedStringKey("profile_language"))
                    .font(.headline)
                    .aeroTextPrimary(theme)

                Picker(selection: Binding(
                    get: { config?.language ?? appState.appLanguage },
                    set: { newValue in changeLanguage(to: newValue) }
                ), label: Text(LocalizedStringKey("profile_language"))) {
                    Text("English").tag("en").aeroTextPrimary(theme)
                    Text("Español").tag("es").aeroTextPrimary(theme)
                }
                .pickerStyle(.segmented)
                .accessibilityLabel(Text(LocalizedStringKey("profile_language")))
                .accessibilityHint(Text("Selecciona el idioma de la aplicación"))
            }
        }
    }

    private var notificationsSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizedStringKey("profile_notifications_settings"))
                    .font(.headline)
                    .aeroTextPrimary(theme)

                Toggle(isOn: Binding(
                    get: { config?.notificationsEnabled ?? true },
                    set: { handleNotificationToggle(enabled: $0) }
                )) {
                    Text(LocalizedStringKey("profile_notifications"))
                        .aeroTextPrimary(theme)
                }
                .accessibilityHint(Text("Activa o desactiva todas las notificaciones"))

                if config?.notificationsEnabled ?? true {
                    Toggle(isOn: Binding(
                        get: { config?.notifyTasks ?? true },
                        set: {
                            updateConfig(\.notifyTasks, value: $0)
                            refreshTaskNotifications()
                        }
                    )) {
                        Text(LocalizedStringKey("profile_notify_tasks"))
                            .aeroTextPrimary(theme)
                    }

                    NavigationLink(destination: NotificationHistoryView().environment(\.managedObjectContext, viewContext)) {
                        Text(LocalizedStringKey("profile_notifications_history"))
                            .aeroTextPrimary(theme)
                    }
                }
            }
        }
    }

    private var appearanceSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(LocalizedStringKey("profile_theme"))
                    .font(.headline)
                    .aeroTextPrimary(theme)

                Picker(selection: Binding(
                    get: { config?.theme ?? "Auto" },
                    set: { newVal in
                        if let cfg = config {
                            cfg.theme = newVal
                            try? ConfigHelper.save(cfg, context: viewContext)
                            self.config = cfg
                        }
                        theme.mode = newVal
                    }
                ), label: Text(LocalizedStringKey("profile_theme"))) {
                    Text(LocalizedStringKey("theme_auto")).tag("Auto").aeroTextPrimary(theme)
                    Text(LocalizedStringKey("theme_light")).tag("Light").aeroTextPrimary(theme)
                    Text(LocalizedStringKey("theme_dark")).tag("Dark").aeroTextPrimary(theme)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var extrasSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    HStack {
                        Image(systemName: "trash")
                        Text(LocalizedStringKey("profile_delete_photo"))
                            .foregroundColor(AeroPalette.danger)
                        Spacer()
                    }
                }

                Button {
                    exportMyData()
                } label: {
                    HStack {
                        Image(systemName: "square.and.arrow.up")
                        Text(LocalizedStringKey("profile_export"))
                            .aeroTextPrimary(theme)
                        Spacer()
                    }
                }

                Button(role: .destructive) {
                    appState.signOut()
                } label: {
                    HStack {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .foregroundColor(.red)
                        Text(LocalizedStringKey("logout"))
                            .foregroundColor(.red)
                        Spacer()
                    }
                }
                .accessibilityLabel(Text("logout"))

                Button(role: .destructive) {
                    showDeleteAccountConfirm = true
                } label: {
                    HStack {
                        Image(systemName: "person.crop.circle.badge.xmark")
                            .foregroundColor(.red)
                        Text(LocalizedStringKey("profile_delete_account"))
                            .foregroundColor(.red)
                        Spacer()
                    }
                }
                .accessibilityLabel(Text("profile_delete_account"))
            }
        }
    }

    // MARK: - Avatar
    private var profileAvatar: some View {
        VStack {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let imgData = user?.profilePicture, let ui = UIImage(data: imgData) {
                        Image(uiImage: ui)
                            .resizable()
                            .scaledToFill()
                            .accessibilityLabel(Text("Foto de perfil"))
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundColor(AeroPalette.textSecondary)
                            .background(Circle().fill(theme.primaryStart).opacity(0.12))
                            .accessibilityLabel(Text("Avatar de perfil predeterminado"))
                    }
                }
                .frame(width: 120, height: 120)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 2))
                .shadow(color: Color.black.opacity(0.16), radius: 6, x: 0, y: 3)
                .id(imageRefreshID)

                Button {
                    showImageSourceOptions = true
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(.white)
                        .background(Circle().fill(theme.accent))
                        .frame(width: 36, height: 36)
                        .shadow(radius: 3)
                }
                .offset(x: -6, y: -6)
                .confirmationDialog(LocalizedStringKey("profile_choose_image"),
                                    isPresented: $showImageSourceOptions,
                                    titleVisibility: .visible) {
                    Button(LocalizedStringKey("profile_take_photo")) {
                        openImagePicker(source: .camera)
                    }
                    Button(LocalizedStringKey("profile_choose_from_gallery")) {
                        openImagePicker(source: .photoLibrary)
                    }
                    Button(LocalizedStringKey("cancel"), role: .cancel) {}
                }
            }
        }
    }

    // MARK: - Lógica / Helpers
    private func loadUserAndConfig() {
        guard let uid = appState.currentUserID else { return }
        let fr: NSFetchRequest<User> = User.fetchRequest()
        fr.predicate = NSPredicate(format: "userID == %@", uid as CVarArg)
        fr.fetchLimit = 1
        if let loadedUser = try? viewContext.fetch(fr).first {
            self.user = loadedUser
            self.usernameText = loadedUser.username ?? ""
            imageRefreshID = UUID()
        }
        if let cfg = ConfigHelper.getOrCreateConfig(for: uid, context: viewContext) {
            self.config = cfg
            appState.appLanguage = cfg.language ?? appState.appLanguage
            UserDefaults.standard.set(cfg.language, forKey: "appLanguage")
        }
    }

    /// Genera el JSON con los datos de esta cuenta y abre el selector para guardarlo.
    private func exportMyData() {
        guard let user = user else { return }
        do {
            exportDocument = JSONFileDocument(data: try UserDataExport.json(for: user))
            showExporter = true
        } catch {
            alertMessage = String(format: LocalizationHelper.shared.localized("profile_export_error"), error.localizedDescription)
            showAlert = true
        }
    }

    /// Borra la cuenta con sesión abierta y todos sus datos, y vuelve a la pantalla de inicio.
    private func deleteAccount() {
        guard let target = user else { return }
        do {
            try AccountDeletion.delete(target, context: viewContext)
            user = nil
            config = nil
            appState.signOut()
        } catch {
            alertMessage = String(format: LocalizationHelper.shared.localized("profile_delete_account_error"), error.localizedDescription)
            showAlert = true
        }
    }

    private func saveProfile() {
        guard let user = user else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            // Rechaza nombres vacíos o ya usados por otra cuenta (antes sobrescribía esa cuenta).
            let name = try AccountValidation.validateUsername(usernameText, for: user.userID, context: viewContext)
            user.username = name
            user.updatedAt = Date()
            usernameText = name
            try viewContext.save()
            alertMessage = LocalizationHelper.shared.localized("profile_saved_success")
            showAlert = true
        } catch let error as UsernameError {
            viewContext.rollback()
            usernameText = user.username ?? ""
            alertMessage = LocalizationHelper.shared.localized(error == .taken ? "error_username_taken" : "error_empty_field")
            showAlert = true
        } catch {
            viewContext.rollback()
            alertMessage = String(format: LocalizationHelper.shared.localized("profile_saved_error"), error.localizedDescription)
            showAlert = true
        }
    }

    private func saveEditedImage() {
        guard let edited = editedUIImage else { return }
        isUploadingImage = true
        let resized = edited.resizeTo(maxDimension: 1024)
        if let data = resized.jpegData(compressionQuality: 0.8) {
            user?.profilePicture = data
            do {
                try viewContext.save()
                imageRefreshID = UUID()
                alertMessage = LocalizationHelper.shared.localized("profile_image_saved")
                showAlert = true
            } catch {
                alertMessage = String(format: LocalizationHelper.shared.localized("profile_image_save_error"), error.localizedDescription)
                showAlert = true
            }
        }
        isUploadingImage = false
    }

    private func handleNotificationToggle(enabled: Bool) {
        guard let uid = appState.currentUserID else { return }
        if let cfg = ConfigHelper.getOrCreateConfig(for: uid, context: viewContext) {
            cfg.notificationsEnabled = enabled
            try? ConfigHelper.save(cfg, context: viewContext)
            self.config = cfg
        }

        if enabled {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            refreshTaskNotifications()
        } else {
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        }
    }

    /// Vuelve a programar (o cancela) los recordatorios de tareas según los interruptores del perfil.
    private func refreshTaskNotifications() {
        if let user = config?.user {
            NotificationHelper.rescheduleAll(forUser: user, context: viewContext)
        }
    }

    private func updateConfig<T>(_ keyPath: ReferenceWritableKeyPath<Config, T>, value: T) {
        if let cfg = config {
            cfg[keyPath: keyPath] = value
            try? ConfigHelper.save(cfg, context: viewContext)
            self.config = cfg
        }
    }

    private func openImagePicker(source: UIImagePickerController.SourceType) {
        if UIImagePickerController.isSourceTypeAvailable(source) {
            imageSource = source
            showingImagePicker = true
        } else {
            if source == .camera {
                alertMessage = LocalizationHelper.shared.localized("profile_camera_unavailable")
            } else {
                alertMessage = LocalizationHelper.shared.localized("profile_source_unavailable")
            }
            showAlert = true
        }
    }

    private func changeLanguage(to newValue: String) {
        if let cfg = config {
            cfg.language = newValue
            try? ConfigHelper.save(cfg, context: viewContext)
            self.config = cfg
        } else if let uid = appState.currentUserID {
            if let cfg = ConfigHelper.getOrCreateConfig(for: uid, context: viewContext) {
                cfg.language = newValue
                try? ConfigHelper.save(cfg, context: viewContext)
                self.config = cfg
            }
        }
        DispatchQueue.main.async {
            UserDefaults.standard.set(newValue, forKey: "appLanguage")
            appState.appLanguage = newValue
        }
    }
}

// MARK: - Avatar Editor
struct AvatarEditorView: View {
    let image: UIImage
    var onSave: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            Spacer()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(Circle())
                .padding()
                .accessibilityLabel(Text("Vista previa de la imagen seleccionada"))
            Spacer()
            HStack {
                Button(LocalizedStringKey("cancel")) { dismiss() }
                    .accessibilityHint(Text("a11y_cancel_image_edit"))
                Spacer()
                Button(LocalizedStringKey("save")) {
                    onSave(image)
                    dismiss()
                }
                .accessibilityHint(Text("Guardar imagen como foto de perfil"))
            }
            .padding()
        }
    }
}
