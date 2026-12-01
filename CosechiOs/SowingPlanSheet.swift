// SowingPlanSheet.swift
// Hoja para elegir la fecha de siembra de un cultivo y generar sus tareas automáticas.

import SwiftUI
import CoreData

struct SowingPlanSheet: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    let crop: Crop

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appState: AppState

    @State private var sowingDate = Date()
    @State private var errorText: String?
    @State private var loadedExisting = false
    /// Latitud conocida (si hay permiso de ubicación) para respetar el hemisferio; se lee una sola vez.
    @State private var latitude: Double?

    private func t(_ key: String) -> String { localization.localized(key) }

    private var stages: [SowingStage] { SowingCalendarHelper.stages(for: crop) }
    private var seasons: [String] { (crop.recommendedSeasons as? [String]) ?? [] }
    private var planned: [PlannedTask] { SowingPlanner.plan(stages: stages, sowingDate: sowingDate) }
    private var fit: SeasonFit { SowingPlanner.seasonFit(on: sowingDate, recommendedSeasons: seasons, latitude: latitude) }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text(t("sowing_date_section"))) {
                    DatePicker(t("sowing_date_label"), selection: $sowingDate, displayedComponents: .date)
                    seasonBanner
                }

                if planned.isEmpty {
                    Section { Text(t("sowing_no_steps")).foregroundColor(.secondary) }
                } else {
                    Section(header: Text(t("sowing_preview_section")),
                            footer: Text(t("sowing_replace_note"))) {
                        ForEach(planned.indices, id: \.self) { i in
                            let item = planned[i]
                            HStack {
                                Text(t(item.titleKey))
                                Spacer()
                                Text(item.dueDate.appFormatted(date: .abbreviated, time: .omitted))
                                    .foregroundColor(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if let errorText = errorText {
                    Section { Text(errorText).foregroundColor(.red) }
                }
            }
            .navigationTitle(t("sowing_plan_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t("cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t("sowing_generate")) { generate() }
                        .disabled(planned.isEmpty)
                }
            }
            .onAppear(perform: loadExistingDate)
        }
    }

    @ViewBuilder private var seasonBanner: some View {
        switch fit {
        case .inSeason:
            Label(t("sowing_in_season"), systemImage: "checkmark.seal.fill")
                .foregroundStyle(AeroPalette.textSuccess)
        case .outOfSeason:
            VStack(alignment: .leading, spacing: 6) {
                Label(t("sowing_out_of_season"), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AeroPalette.textWarning)
                if let suggested = SowingPlanner.nextSuitableDate(from: sowingDate, recommendedSeasons: seasons, latitude: latitude) {
                    Button(String(format: t("sowing_use_suggested"), suggested.appFormatted(date: .abbreviated, time: .omitted))) {
                        sowingDate = suggested
                    }
                }
            }
        case .unknown:
            EmptyView()
        }
    }

    /// Si el cultivo ya tiene un plan, se parte de su fecha de siembra.
    private func loadExistingDate() {
        guard !loadedExisting else { return }
        loadedExisting = true
        latitude = ClimateCache.load()?.latitude
        guard let uid = appState.currentUserID else { return }
        let collections = (crop.userCollections as? Set<UserCollection>) ?? []
        if let existing = collections.first(where: { $0.user?.userID == uid })?.sowingDate {
            sowingDate = existing
        }
    }

    private func generate() {
        guard let uid = appState.currentUserID else {
            errorText = t("sowing_error_no_user")
            return
        }
        do {
            try SowingCalendarHelper.generatePlan(for: crop, userID: uid, sowingDate: sowingDate, context: viewContext)
            NotificationCenter.default.post(name: .userCollectionsChanged, object: nil)
            dismiss()
        } catch {
            errorText = t("sowing_error_generic")
            print("❌ SowingPlanSheet.generate error: \(error.localizedDescription)")
        }
    }
}
