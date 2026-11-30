import SwiftUI

struct LoginView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var authVM = AuthViewModel()

    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            // 🌈 Fondo de bienvenida
            AssetBackground(AssetName.welcomeBackground, scrim: AeroPalette.imageScrim)

            // ✨ Círculos difusos
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 260, height: 260)
                    .blur(radius: 60)
                    .offset(x: -120, y: -200)

                Circle()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: 220, height: 220)
                    .blur(radius: 50)
                    .offset(x: 140, y: -120)

                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 300, height: 300)
                    .blur(radius: 70)
                    .offset(x: 100, y: 260)
            }
            .ignoresSafeArea()

            // 📋 Contenido
            VStack(spacing: 22) {
                Spacer().frame(height: 80)

                Text("login_title")
                    .font(AeroFont.largeTitle)
                    .foregroundColor(AeroPalette.onImage)
                    .shadow(radius: 3)

                // Email
                TextField("login_email", text: $email)
                    .keyboardType(.emailAddress)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .aeroTextField()
                    .accessibilityLabel("login_email")
                    .accessibilityHint(Text("a11y_enter_email"))

                // Password
                SecureField("login_password", text: $password)
                    .aeroTextField()
                    .accessibilityLabel("login_password")
                    .accessibilityHint(Text("a11y_enter_password"))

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

                // Botón Login
                Button {
                    Task { await login() }
                } label: {
                    if isLoading {
                        ProgressView()
                            .tint(.white)
                            .accessibilityLabel("loading")
                            .accessibilityHint(Text("a11y_processing_login"))
                    } else {
                        Text("login_button")
                    }
                }
                .buttonStyle(.aeroPrimary)
                .disabled(isLoading)
                .accessibilityLabel("login_button")
                .accessibilityHint(Text("a11y_login_hint"))

                Spacer()
            }
            .padding(.horizontal, 24)
            .navigationTitle("login_navtitle")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Lógica de login
    private func login() async {
        isLoading = true
        errorMessage = nil

        do {
            try await authVM.login(email: email, password: password)
            if let uid = authVM.currentUserID {
                appState.signIn(userID: uid, context: viewContext, rescheduleNotifications: true)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}
