import SwiftUI

struct RegisterView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var authVM = AuthViewModel()

    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""

    @State private var showPassword = false
    @State private var showConfirmPassword = false

    @State private var errorMessage: String?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            // 🌈 Fondo de bienvenida (igual que Login)
            AssetBackground(AssetName.welcomeBackground, scrim: AeroPalette.imageScrim)

            // ✨ Círculos difusos estilo "aero bubbles"
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 280, height: 280)
                    .blur(radius: 60)
                    .offset(x: -140, y: -200)

                Circle()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: 240, height: 240)
                    .blur(radius: 50)
                    .offset(x: 160, y: -100)

                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 300, height: 300)
                    .blur(radius: 70)
                    .offset(x: 100, y: 300)
            }
            .ignoresSafeArea()

            // 📋 Contenido principal
            VStack(spacing: 20) {
                Spacer().frame(height: 95)

                Text("register_title")
                    .font(AeroFont.largeTitle)
                    .foregroundColor(AeroPalette.onImage)
                    .shadow(radius: 3)

                // Nombre de usuario
                TextField("register_username", text: $username)
                    .aeroTextField()
                    .accessibilityLabel("register_username")
                    .accessibilityHint(Text("profile_username_hint"))

                // Email
                TextField("register_email", text: $email)
                    .keyboardType(.emailAddress)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .aeroTextField()
                    .accessibilityLabel("register_email")
                    .accessibilityHint(Text("a11y_enter_email"))

                // Contraseña
                HStack {
                    if showPassword {
                        TextField("register_password", text: $password)
                            .textContentType(.newPassword)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .aeroTextField()
                            .accessibilityLabel("register_password")
                            .accessibilityHint(Text("a11y_enter_password"))
                    } else {
                        SecureField("register_password", text: $password)
                            .textContentType(.newPassword)
                            .aeroTextField()
                            .accessibilityLabel("register_password")
                            .accessibilityHint(Text("a11y_enter_password"))
                    }

                    Button { showPassword.toggle() } label: {
                        Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                            .foregroundColor(AeroPalette.onImage.opacity(0.85))
                    }
                    .accessibilityLabel("toggle_password_visibility")
                    .accessibilityHint(Text("toggle_password_visibility"))
                }

                // Confirmar contraseña
                HStack {
                    if showConfirmPassword {
                        TextField("register_confirm_password", text: $confirmPassword)
                            .textContentType(.newPassword)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .aeroTextField()
                            .accessibilityLabel("register_confirm_password")
                            .accessibilityHint(Text("a11y_reenter_password"))
                    } else {
                        SecureField("register_confirm_password", text: $confirmPassword)
                            .textContentType(.newPassword)
                            .aeroTextField()
                            .accessibilityLabel("register_confirm_password")
                            .accessibilityHint(Text("a11y_reenter_password"))
                    }

                    Button { showConfirmPassword.toggle() } label: {
                        Image(systemName: showConfirmPassword ? "eye.slash.fill" : "eye.fill")
                            .foregroundColor(AeroPalette.onImage.opacity(0.85))
                    }
                    .accessibilityLabel("toggle_confirm_password_visibility")
                    .accessibilityHint(Text("toggle_confirm_password_visibility"))
                }

                // Errores
                if let error = errorMessage {
                    Text(error)
                        .foregroundColor(AeroPalette.danger)
                        .font(AeroFont.caption)
                        .padding(8)
                        .background(AeroPalette.fieldFill, in: RoundedRectangle(cornerRadius: AeroMetrics.controlRadius, style: .continuous))
                        .accessibilityLabel("error_message")
                        .accessibilityHint(error)
                }

                // Botón Registrar
                Button {
                    Task { await register() }
                } label: {
                    if isLoading {
                        ProgressView()
                            .tint(.white)
                            .accessibilityLabel("loading")
                            .accessibilityHint(Text("a11y_processing_register"))
                    } else {
                        Text("register_button")
                    }
                }
                .buttonStyle(.aeroPrimary)
                .disabled(isLoading)
                .accessibilityLabel("register_button")
                .accessibilityHint("a11y_register_button")

                Spacer()
            }
            .padding(.horizontal, 24)
            .navigationTitle("register_navtitle")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Lógica de registro
    private func register() async {
        guard password == confirmPassword else {
            errorMessage = localization.localized("error_password_mismatch")
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            try await authVM.register(username: username, email: email, password: password)
            if let uid = authVM.currentUserID {
                appState.signIn(userID: uid, context: viewContext, rescheduleNotifications: false)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}
