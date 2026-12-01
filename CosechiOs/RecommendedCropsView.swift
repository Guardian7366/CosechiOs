// RecommendedCropsView.swift
import SwiftUI
import CoreData

struct RecommendedCropsView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appState: AppState

    @State private var recommendations: [CropRecommendation] = []
    @State private var isLoading = false
    @State private var showMessage: String? = nil

    @StateObject private var location = LocationProvider()
    @State private var climate: ClimateContext? = ClimateCache.load()
    @State private var weatherUnavailable = false

    var body: some View {
        FrutigerAeroBackground {
            ScrollView {
                VStack(spacing: 16) {
                    // ✅ Encabezado bonito
                    AeroHeader(
                        localization.localized("recommendations_title"),
                        subtitle: localization.localized("recommendations_subtitle")
                    )
                    // Ocultamos de VoiceOver porque es decorativo
                    .accessibilityHidden(true)

                    climateBanner
                        .padding(.horizontal)

                    if isLoading {
                        ProgressView()
                            .padding()
                            .accessibilityLabel(Text(localization.localized("loading")))
                    } else if recommendations.isEmpty {
                        VStack(spacing: 8) {
                            Image(AssetName.emptyRecommendations)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 200, maxHeight: 200)
                                .accessibilityHidden(true)
                            Text(localization.localized("recommendations_no_results"))
                                .foregroundColor(.secondary)
                                .accessibilityLabel(Text(localization.localized("recommendations_no_results")))
                        }
                        .padding()
                    } else {
                        // ✅ Cards en stack vertical
                        LazyVStack(spacing: 14) {
                            ForEach(recommendations) { rec in
                                RecommendationCard(rec: rec) {
                                    addCrop(rec.crop)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.top, 8)
            }
            .navigationTitle(LocalizedStringKey("recommendations_title"))
            .onAppear {
                loadRecommendations()
                // Si el permiso ya estaba concedido, se actualiza el clima sin preguntar nada.
                if location.access == .authorized { location.start() }
                // Si el usuario retiró el permiso, se olvida el clima guardado.
                if location.access == .denied { climate = nil; ClimateCache.clear(); loadRecommendations() }
            }
            // Cada vez que llega una ubicación nueva se consulta el clima y se recalcula.
            // El permiso puede cambiar desde Ajustes sin que esta vista se recree.
            .onChange(of: appLocale) { _, _ in loadRecommendations() }
            .onChange(of: location.access) { _, newAccess in
                if newAccess == .denied {
                    climate = nil
                    ClimateCache.clear()
                    loadRecommendations()
                }
            }
            .onChange(of: location.latitude) { _, _ in
                Task { await refreshWeather() }
            }
            .alert(item: $showMessage) { msg in
                Alert(
                    title: Text(msg),
                    dismissButton: .default(Text(LocalizedStringKey("ok")))
                )
            }
        }
    }

    // MARK: - Clima y ubicación

    @ViewBuilder
    private var climateBanner: some View {
        let l = localization
        switch location.access {
        case .notDetermined:
            // El permiso solo se pide cuando el usuario toca el botón, con la explicación a la vista.
            climateCard(icon: "location.circle", text: l.localized("recommendations_location_prompt")) {
                Button(l.localized("recommendations_location_enable")) { location.start() }
                    .buttonStyle(.borderedProminent)
            }
        case .denied:
            // Plan B: las recomendaciones siguen funcionando con temporada, dificultad y experiencia.
            climateCard(icon: "location.slash", text: l.localized("recommendations_location_denied")) {
                Button(l.localized("recommendations_location_settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
            }
        case .authorized:
            if let w = climate?.weather {
                climateCard(icon: "thermometer.medium",
                            text: String(format: l.localized("recommendations_weather_summary"),
                                         Int(w.avgTemp.rounded()), Int(w.minTemp.rounded()), Int(w.maxTemp.rounded()))) { EmptyView() }
            } else if weatherUnavailable || location.lookupFailed {
                climateCard(icon: "wifi.exclamationmark", text: l.localized("recommendations_weather_unavailable")) { EmptyView() }
            } else {
                climateCard(icon: "location", text: l.localized("recommendations_weather_loading")) { EmptyView() }
            }
        }
    }

    private func climateCard<Extra: View>(icon: String, text: String, @ViewBuilder extra: () -> Extra) -> some View {
        GlassCard {
            HStack(spacing: 10) {
                Image(systemName: icon).accessibilityHidden(true)
                Text(text).font(.caption).foregroundColor(.secondary)
                Spacer(minLength: 0)
                extra()
            }
        }
        .accessibilityElement(children: .combine)
    }

    @MainActor
    private func refreshWeather() async {
        guard let lat = location.latitude, let lon = location.longitude else { return }
        weatherUnavailable = false
        let snapshot = await WeatherService.fetch(latitude: lat, longitude: lon)
        // Si el permiso se retiró mientras se esperaba la respuesta, se descarta el resultado.
        guard location.access == .authorized else { return }
        // Aun sin clima se guarda la latitud (redondeada ~11 km): sirve para acertar la estación del hemisferio sur.
        // Si el servicio falla se conserva el pronóstico anterior con SU fecha original, para que caduque a tiempo.
        let ctx = ClimateContext(
            latitude: WeatherService.coarse(lat),
            weather: snapshot ?? climate?.weather,
            weatherFetchedAt: snapshot != nil ? Date() : climate?.weatherFetchedAt
        )
        weatherUnavailable = (snapshot == nil && climate?.weather == nil)
        climate = ctx
        ClimateCache.save(ctx)
        loadRecommendations()
    }

    // MARK: - Actions

    private func loadRecommendations() {
        // viewContext solo debe usarse en el hilo principal.
        isLoading = true
        recommendations = RecommendationHelper.recommendCrops(
            context: viewContext,
            forUserID: appState.currentUserID,
            maxResults: 12,
            climate: climate
        )
        isLoading = false
    }

    private func addCrop(_ crop: Crop) {
        guard let uid = appState.currentUserID else {
            self.showMessage = localization.localized("recommendations_error_not_logged")
            return
        }

        do {
            let added = try RecommendationHelper.addCropToUserCollection(
                crop: crop,
                userID: uid,
                context: viewContext
            )
            if added {
                self.showMessage = localization.localized("recommendations_added")
            } else {
                self.showMessage = localization.localized("recommendations_in_collection")
            }
            loadRecommendations() // recargar después de agregar
        } catch {
            self.showMessage = error.localizedDescription
        }
    }
}

// MARK: - Recommendation Card (Frutiger Aero estilo + accesibilidad)
private struct RecommendationCard: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    let rec: CropRecommendation
    let onAdd: () -> Void

    var body: some View {
        GlassCard {
            HStack(alignment: .top, spacing: 12) {
                CropArtwork(crop: rec.crop, width: 72, height: 72)

                // Texto descriptivo
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(localization.localized(rec.crop.name ?? "crop_default"))
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)

                        Spacer()

                        Text(String(format: "%.0f", rec.score))
                            .font(.caption2)
                            .padding(6)
                            .background(AeroPalette.fieldFill)
                            .cornerRadius(8)
                            .accessibilityLabel(Text("\(Int(rec.score))"))
                            .accessibilityHint(Text(localization.localized("recommendations_score_hint")))
                    }

                    if let cat = rec.crop.category, !cat.isEmpty {
                        Text(localization.localized(cat))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .accessibilityLabel(Text(localization.localized(cat)))
                    }

                    ForEach(rec.reasons.prefix(4), id: \.self) { reason in
                        Text(verbatim: reason)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .accessibilityLabel(Text(verbatim: reason))
                    }
                }
                .accessibilityElement(children: .combine)

                Spacer()

                // Botón agregar
                Button(action: onAdd) {
                    Text(LocalizedStringKey("recommendations_add"))
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint(Text(localization.localized("recommendations_add_hint")))
            }
        }
        // Agrupamos toda la card para que VoiceOver lea de forma natural
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("\(localization.localized(rec.crop.name ?? "crop_default")), \(localization.localized(rec.crop.category ?? ""))"))
    }
}

// MARK: - Alert string helper
extension String: Identifiable {
    public var id: String { self }
}
