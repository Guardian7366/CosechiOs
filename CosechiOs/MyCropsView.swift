// MyCropsView.swift
import SwiftUI
import CoreData

struct MyCropsView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @EnvironmentObject var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext

    @State private var userCollections: [UserCollection] = []
    @State private var observer: NSObjectProtocol?
    private let notificationCenter = NotificationCenter.default

    var body: some View {
        ZStack {
            // 🌿 Fondo Frutiger Aero estilo jardín
            LinearGradient(
                gradient: Gradient(colors: [
                    Color.green.opacity(0.6),
                    Color.blue.opacity(0.4),
                    Color.green.opacity(0.5)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .overlay(
                Circle()
                    .fill(Color.green.opacity(0.25))
                    .blur(radius: 120)
                    .offset(x: -150, y: -200)
            )
            .overlay(
                Circle()
                    .fill(Color.teal.opacity(0.2))
                    .blur(radius: 100)
                    .offset(x: 180, y: 250)
            )

            VStack {
                if userCollections.isEmpty {
                    // Mensaje vacío estilizado
                    VStack(spacing: 12) {
                        Image(AssetName.emptyMyCrops)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 220, maxHeight: 220)
                            .accessibilityHidden(true) // 👈 evita lectura doble

                        Text(localization.localized("mycrops_empty"))
                            .foregroundColor(.secondary)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .padding()
                            .accessibilityLabel(Text(localization.localized("mycrops_empty")))
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(userCollections, id: \.self) { uc in
                                if let crop = uc.crop {
                                    NavigationLink(destination: CropDetailView(crop: crop)) {
                                        HStack(spacing: 16) {
                                            CropArtwork(crop: crop, width: 60, height: 60)

                                            VStack(alignment: .leading, spacing: 6) {
                                                Text(
                                                    localization.localized(
                                                        crop.name ?? "crop_default"
                                                    )
                                                )
                                                .font(.headline)
                                                .foregroundColor(AeroPalette.textPrimary)
                                                .accessibilityHidden(true)

                                                if let categoryKey = crop.category {
                                                    Text(localization.localized(categoryKey))
                                                        .font(.subheadline)
                                                        .foregroundColor(AeroPalette.textPrimary.opacity(0.8))
                                                        .accessibilityHidden(true)
                                                }
                                            }

                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
                                                .accessibilityHidden(true)
                                        }
                                        .padding()
                                        .aeroSurface(cornerRadius: 20)
                                        // ♿ VoiceOver: Tarjeta como un solo elemento
                                        .accessibilityElement(children: .combine)
                                        .accessibilityLabel(
                                            Text(localization.localized(crop.name ?? "crop_default"))
                                        )
                                        .accessibilityValue(
                                            Text(localization.localized(crop.category ?? ""))
                                        )
                                        .accessibilityHint(
                                            Text(localization.localized("crop_open_detail"))
                                        )
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
        }
        .navigationTitle(
            Text(localization.localized("menu_my_crops"))
                .foregroundColor(AeroPalette.textPrimary)
        )
        .onAppear {
            loadUserCollections()
            observer = notificationCenter.addObserver(forName: .userCollectionsChanged, object: nil, queue: .main) { _ in
                loadUserCollections()
            }
        }
        .onDisappear {
            if let obs = observer {
                notificationCenter.removeObserver(obs)
                observer = nil
            }
        }
    }

    private func loadUserCollections() {
        guard let userID = appState.currentUserID else {
            DispatchQueue.main.async { self.userCollections = [] }
            return
        }

        viewContext.perform {
            let fr: NSFetchRequest<UserCollection> = UserCollection.fetchRequest()
            fr.predicate = NSPredicate(format: "user.userID == %@", userID as CVarArg)
            fr.sortDescriptors = [NSSortDescriptor(keyPath: \UserCollection.addedAt, ascending: false)]
            let results = (try? viewContext.fetch(fr)) ?? []
            DispatchQueue.main.async {
                self.userCollections = results
            }
        }
    }
}
