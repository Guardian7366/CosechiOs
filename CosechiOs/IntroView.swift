import SwiftUI

struct IntroView: View {
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        if appState.isAuthenticated {
            // La barra de pestañas gestiona sus propias NavigationStack por pestaña.
            MainMenuView()
        } else {
            NavigationStack {
                ZStack {
                    // 🌿 Fondo de bienvenida
                    AssetBackground(AssetName.welcomeBackground, scrim: AeroPalette.imageScrim)
                    
                    VStack(spacing: 24) {
                        Spacer()

                        Image(AssetName.logo)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 140, height: 140)
                            .shadow(radius: 6)
                            .accessibilityHidden(true)

                        // Título y subtítulo localizados
                        Text(LocalizedStringKey("intro_title"))
                            .font(AeroFont.largeTitle)
                            .multilineTextAlignment(.center)
                            .foregroundColor(AeroPalette.onImage)
                            .shadow(radius: 3)
                            .accessibilityAddTraits(.isHeader)

                        Text(LocalizedStringKey("intro_subtitle"))
                            .font(AeroFont.body)
                            .foregroundColor(AeroPalette.onImage.opacity(0.92))
                            .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 1)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)

                        Spacer()
                        
                        // Botón de registro
                        NavigationLink(destination: RegisterView()) {
                            Text(LocalizedStringKey("register"))
                        }
                        .buttonStyle(.aeroPrimary)
                        .padding(.horizontal)
                        .accessibilityLabel(Text("register"))

                        // Botón de login
                        NavigationLink(destination: LoginView()) {
                            Text(LocalizedStringKey("login"))
                        }
                        .buttonStyle(.aeroSecondary)
                        .padding(.horizontal)
                        .accessibilityLabel(Text("login"))
                        
                        Spacer()
                    }
                    .padding()
                }
                .navigationTitle("")
                .navigationBarHidden(true)
            }
        }
    }
}

#Preview {
    IntroView().environmentObject(AppState())
}

