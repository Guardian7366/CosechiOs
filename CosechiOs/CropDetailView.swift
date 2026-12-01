// CropDetailView.swift
import SwiftUI
import CoreData
import UIKit
import Foundation

extension Notification.Name {
    static let userCollectionsChanged = Notification.Name("userCollectionsChanged")
}

struct CropDetailView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    let crop: Crop
    @EnvironmentObject var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext

    @State private var isInCollection = false
    @State private var showingTaskSheet = false
    @State private var showingSowingSheet = false
    @State private var stepProgress: [UUID: Bool] = [:]

    @State private var progressLogs: [ProgressLog] = []
    @State private var showingAddProgress = false
    @State private var selectedLog: ProgressLog? = nil

    @FetchRequest private var fetchedTasks: FetchedResults<TaskEntity>

    init(crop: Crop) {
        self.crop = crop
        let request: NSFetchRequest<TaskEntity> = TaskEntity.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \TaskEntity.dueDate, ascending: true)]
        _fetchedTasks = FetchRequest(fetchRequest: request)
    }

    var body: some View {
        ZStack {
            // 🌿 Fondo inspirado en naturaleza digital
            LinearGradient(
                gradient: Gradient(colors: [
                    Color.green.opacity(0.7),
                    Color.blue.opacity(0.5),
                    Color.green.opacity(0.6)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .overlay(
                Circle()
                    .fill(Color.green.opacity(0.25))
                    .blur(radius: 120)
                    .offset(x: -120, y: -150)
            )
            .overlay(
                Circle()
                    .fill(Color.teal.opacity(0.2))
                    .blur(radius: 100)
                    .offset(x: 150, y: 250)
            )

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    imageHeaderSection
                    glassCard { headerSection }
                    glassCard { seasonsSection }
                    glassCard { collectionButtons }
                    if !filteredTasks.isEmpty { glassCard { tasksSection } }
                    if let steps = crop.steps as? Set<Step>, !steps.isEmpty { glassCard { stepsSection } }
                    glassCard { progressSection }
                    glassCard { infoSection }
                }
                .padding()
            }
        }
        .navigationTitle(Text(localizedName()))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { onAppearActions() }
        .sheet(isPresented: $showingTaskSheet) {
            AddTaskView(crop: crop)
                .environment(\.managedObjectContext, viewContext)
                .environmentObject(appState)
        }
        .sheet(isPresented: $showingSowingSheet) {
            SowingPlanSheet(crop: crop)
                .environment(\.managedObjectContext, viewContext)
                .environmentObject(appState)
        }
        .sheet(isPresented: $showingAddProgress) {
            AddProgressLogView(crop: crop)
                .environment(\.managedObjectContext, viewContext)
                .environmentObject(appState)
                .onDisappear { loadProgressLogs() }
        }
        .sheet(item: $selectedLog) { log in
            EditProgressLogView(log: log)
                .environment(\.managedObjectContext, viewContext)
                .onDisappear { loadProgressLogs() }
        }
    }

    // MARK: - Glass wrapper
    private func glassCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding()
        .aeroSurface(cornerRadius: 20)
    }
}

// MARK: - UI Sections
extension CropDetailView {
    @ViewBuilder private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
               HStack(alignment: .center) {
                   Text(localizedName())
                       .font(.title)
                       .bold()
                       .foregroundColor(AeroPalette.textPrimary)

                   Spacer()

                   Text(localizedDifficultyKey(crop.difficulty ?? ""))
                       .font(.caption2)
                       .bold()
                       .padding(8)
                       .background(difficultyColor(crop.difficulty ?? ""))
                       .cornerRadius(10)
                       .foregroundColor(.white) // sobre color sólido de dificultad
               }

               if let descKey = crop.cropDescription, !descKey.isEmpty {
                   Text(localization.localized(descKey))
                       .font(.body)
                       .foregroundColor(AeroPalette.textPrimary.opacity(0.85))
               }

               if let catKey = crop.category {
                   Text(localization.localized(catKey))
                       .font(.caption)
                       .padding(.vertical, 4)
                       .padding(.horizontal, 8)
                       .background(Color.green.opacity(0.25))
                       .cornerRadius(8)
                       .foregroundColor(AeroPalette.textPrimary)
               }

               if isRecommendedNow() {
                   Text(localization.localized("crop_recommended_now"))
                       .font(.caption2)
                       .padding(6)
                       .background(Color.green.opacity(0.3))
                       .cornerRadius(8)
                       .foregroundColor(AeroPalette.textPrimary)
               }
           }
    }
    
    private var imageHeaderSection: some View {
        CropArtwork(crop: crop, height: 220, cornerRadius: 16)
            .shadow(radius: 4)
            .padding(.bottom, 4)
    }

    @ViewBuilder private var seasonsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.localized("crop_seasons"))
                .font(.headline)
                .foregroundColor(AeroPalette.textPrimary)

            if let stored = crop.recommendedSeasons as? [String], !stored.isEmpty {
                HStack(spacing: 12) {
                    ForEach(stored, id: \.self) { s in
                        HStack {
                            Text(seasonEmoji(for: s))
                            Text(localization.localized(s))
                                .font(.subheadline)
                        }
                        .padding(6)
                        .background(AeroPalette.fieldFill)
                        .cornerRadius(8)
                        .foregroundColor(AeroPalette.textPrimary)
                    }
                }
            } else {
                Text(localization.localized("crop_seasons_none"))
                    .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
            }
        }
    }

    @ViewBuilder private var collectionButtons: some View {
        Button(action: toggleCollection) {
            Label(
                isInCollection ? localization.localized("crop_remove_my") : localization.localized("crop_add_my"),
                systemImage: isInCollection ? "minus.circle.fill" : "plus.circle.fill"
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(isInCollection ? .red : .green)
        .accessibilityHint(Text(localization.localized("crop_collection_hint")))

        if isInCollection {
            Button { showingSowingSheet = true } label: {
                Label(localization.localized("sowing_plan_button"), systemImage: "calendar.badge.clock")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)

            Button { showingTaskSheet = true } label: {
                Label(localization.localized("crop_add_task"), systemImage: "calendar.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .accessibilityLabel(Text(localization.localized("crop_add_task")))
        }
    }

    @ViewBuilder private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.localized("crop_tasks_title"))
                .font(.headline)
                .foregroundColor(AeroPalette.textPrimary)

            ForEach(filteredTasks) { task in
                let title = SowingCalendarHelper.localizedText(for: task, using: localization).title ?? localization.localized("task_default")
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.subheadline)
                            .strikethrough(task.status == "completed")
                            .foregroundColor(AeroPalette.textPrimary)

                        if let date = task.dueDate {
                            Text("⏰ \(date.appFormatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
                        }
                    }
                    .accessibilityElement(children: .combine) // 👈 une toda la fila como 1 elemento
                    .accessibilityLabel(Text(title))
                    .accessibilityValue(Text(task.status == "completed"
                                             ? localization.localized("task_completed")
                                             : localization.localized("task_pending")))
                    .accessibilityHint(Text(localization.localized("task_toggle_hint")))
                    
                    Spacer()

                    if task.status != "completed" {
                        Button {
                            TaskHelper.completeTask(task, context: viewContext)
                        } label: {
                            Image(systemName: "circle")
                                .font(.title3)
                                .foregroundStyle(AeroPalette.textAccent)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("crop_mark_task_complete"))
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AeroPalette.textSuccess)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    @ViewBuilder private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.localized("crop_steps"))
                .font(.headline)
                .foregroundColor(AeroPalette.textPrimary)

            let stepsSet = (crop.steps as? Set<Step>) ?? []
            let sortedSteps: [Step] = stepsSet.sorted { $0.order < $1.order }
            let total = sortedSteps.count
            let completed = sortedSteps.filter { stepProgress[$0.stepID ?? UUID()] == true }.count

            Text(localization.format("crop_steps_progress", completed, total))
                .font(.subheadline)
                .foregroundStyle(AeroPalette.textSecondary)

            ProgressView(value: Double(completed), total: Double(total))
                .tint(.green)
                .padding(.vertical, 4)

            ForEach(sortedSteps, id: \.self) { step in
                if let stepID = step.stepID {
                    HStack(alignment: .top, spacing: 8) {
                        Button { toggleStep(step) } label: {
                            Image(systemName: stepProgress[stepID] == true ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .frame(minWidth: 44, minHeight: 44)
                                .foregroundColor(stepProgress[stepID] == true ? AeroPalette.textSuccess : AeroPalette.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(localization.localized(step.title ?? "")))
                        .accessibilityValue(Text(stepProgress[stepID] == true
                                                 ? localization.localized("step_completed")
                                                 : localization.localized("step_pending")))
                        .accessibilityHint(Text(localization.localized("step_toggle_hint")))
                        
                        VStack(alignment: .leading, spacing: 4) {
                            if let stepKey = step.title {
                                Text(localization.localized(stepKey))
                                    .foregroundColor(AeroPalette.textPrimary)
                                    .strikethrough(stepProgress[stepID] == true)
                            }

                            if step.estimateDuration > 0 {
                                Text(localization.count("crop_step_days", Int(step.estimateDuration)))
                                    .font(.caption2)
                                    .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
                            }

                            if let sd = step.stepDescription, !sd.isEmpty {
                                let resolved = localization.localized(sd)
                                if resolved.contains("%@") {
                                    let stepTitleLocalized = localization.localized(step.title ?? "")
                                    Text(String(format: resolved, stepTitleLocalized))
                                        .font(.caption2)
                                        .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
                                } else {
                                    Text(resolved)
                                        .font(.caption2)
                                        .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var progressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.localized("crop_progress_title"))
                .font(.headline)
                .foregroundColor(AeroPalette.textPrimary)

            if progressLogs.isEmpty {
                Text(localization.localized("crop_progress_empty"))
                    .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
            } else {
                ForEach(progressLogs, id: \.progressID) { log in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(log.date ?? Date(), style: .date)
                                .font(.caption)
                                .foregroundColor(AeroPalette.textPrimary.opacity(0.7))

                            if let categoryKey = log.category {
                                Text(localization.localized(ProgressCategory.normalizedKey(categoryKey)))
                                    .font(.caption2)
                                    .padding(4)
                                    .background(Color.blue.opacity(0.25))
                                    .cornerRadius(6)
                                    .foregroundColor(AeroPalette.textPrimary)
                            }

                            Spacer()

                            Button { selectedLog = log } label: {
                                Image(systemName: "pencil")
                                    .foregroundColor(AeroPalette.textPrimary.opacity(0.8))
                            }

                            Button(role: .destructive) {
                                ProgressLogHelper.deleteLog(log, context: viewContext)
                                loadProgressLogs()
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundColor(.red)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(localization.localized("progress_log_entry")))
                        .accessibilityValue(Text(log.note ?? ""))
                        
                        if let note = log.note {
                            Text(note)
                                .foregroundColor(AeroPalette.textPrimary)
                        }

                        if let data = log.imageData, let img = UIImage(data: data) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 150)
                                .cornerRadius(8)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Button { showingAddProgress = true } label: {
                Label(localization.localized("crop_add_progress"), systemImage: "plus.circle")
            }
            .foregroundColor(.green)
        }
    }

    @ViewBuilder private var infoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.localized("crop_recommendations"))
                .font(.headline)
                .foregroundColor(AeroPalette.textPrimary)

            if let stepsSet = crop.steps as? Set<Step>, !stepsSet.isEmpty {
                let totalDays = stepsSet.reduce(0) { $0 + Int($1.estimateDuration) }
                Text("⏳ " + localization.count("crop_estimated_duration", totalDays))
                    .font(.subheadline)
                    .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
            }

            if let info = crop.info {
                Group {
                    if let soilKey = info.soilType { Text("🌱 \(localization.localized("crop_soil")): \(localization.localized(soilKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_soil")))
                            .accessibilityValue(Text(localization.localized(soilKey)))
                    }
                    if let wateringKey = info.watering { Text("💧 \(localization.localized("crop_watering")): \(localization.localized(wateringKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_watering")))
                            .accessibilityValue(Text(localization.localized(wateringKey)))
                        
                    }
                    if let sunKey = info.sunlight { Text("☀️ \(localization.localized("crop_sunlight")): \(localization.localized(sunKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_sunlight")))
                            .accessibilityValue(Text(localization.localized(sunKey)))
                    }
                    if let tempKey = info.temperatureRange { Text("🌡 \(localization.localized("crop_temperature")): \(localization.localized(tempKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_temperature")))
                            .accessibilityValue(Text(localization.localized(tempKey)))
                    }
                    if let fertKey = info.fertilizationTips { Text("🧪 \(localization.localized("crop_fertilization")): \(localization.localized(fertKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_fertilization")))
                            .accessibilityValue(Text(localization.localized(fertKey)))
                    }
                    if let climateKey = info.climate { Text("🌍 \(localization.localized("crop_climate")): \(localization.localized(climateKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_climate")))
                            .accessibilityValue(Text(localization.localized(climateKey)))
                    }
                    if let plKey = info.plagues { Text("🐛 \(localization.localized("crop_plagues")): \(localization.localized(plKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_plagues")))
                            .accessibilityValue(Text(localization.localized(plKey)))
                    }
                    if let companionsKey = info.companions { Text("🤝 \(localization.localized("crop_companions")): \(localization.localized(companionsKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_companions")))
                            .accessibilityValue(Text(localization.localized(companionsKey)))
                    }
                    if info.germinationDays > 0 { Text("🌱 " + localization.count("crop_germination_days", Int(info.germinationDays)))
                    }
                    if let freqKey = info.wateringFrequency { Text("💧 \(localization.localized("crop_watering_frequency")): \(localization.localized(freqKey))")
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(localization.localized("crop_watering_frequency")))
                            .accessibilityValue(Text(localization.localized(freqKey)))
                    }

                    if let months = info.harvestMonths as? [String], !months.isEmpty {
                        let mapped = months.map { localization.localized($0) }.joined(separator: ", ")
                        Text("🌾 \(localization.localized("crop_harvest_months")): \(mapped)")
                    }
                }
                .foregroundColor(AeroPalette.textPrimary.opacity(0.9))
                .font(.subheadline)
            } else {
                Text(localization.localized("crop_info_unavailable"))
                    .foregroundColor(AeroPalette.textPrimary.opacity(0.7))
            }
        }
    }
}

// MARK: - Helpers
extension CropDetailView {
    private func onAppearActions() {
        if let userID = appState.currentUserID {
            if let cid = crop.cropID {
                isInCollection = UserCollectionHelper.isInCollection(cropID: cid, for: userID, context: viewContext)
            }
            loadStepProgress(for: userID)
        }
        loadProgressLogs()
    }

    private var filteredTasks: [TaskEntity] {
        guard let uid = appState.currentUserID else { return [] }
        return fetchedTasks.filter { task in
            task.crop == crop && task.user?.userID == uid
        }
    }

    private func loadStepProgress(for userID: UUID) {
        if let steps = crop.steps as? Set<Step> {
            var map: [UUID: Bool] = [:]
            for step in steps {
                if let sid = step.stepID {
                    let completed = StepProgressHelper.isCompleted(step, userID: userID, context: viewContext)
                    map[sid] = completed
                }
            }
            stepProgress = map
        }
    }

    private func loadProgressLogs() {
        guard let uid = appState.currentUserID else {
            progressLogs = []
            return
        }
        progressLogs = ProgressLogHelper.fetchLogs(for: crop, userID: uid, context: viewContext)
    }

    private func toggleStep(_ step: Step) {
        guard let userID = appState.currentUserID else { return }
        StepProgressHelper.toggleStep(step, userID: userID, context: viewContext)
        loadStepProgress(for: userID)
    }

    private func toggleCollection() {
        guard let userID = appState.currentUserID, let cid = crop.cropID else { return }
        do {
            if UserCollectionHelper.isInCollection(cropID: cid, for: userID, context: viewContext) {
                try UserCollectionHelper.removeCrop(cropID: cid, for: userID, context: viewContext)
                isInCollection = false
            } else {
                let added = try UserCollectionHelper.addCrop(cropID: cid, for: userID, context: viewContext)
                isInCollection = added
            }
            isInCollection = UserCollectionHelper.isInCollection(cropID: cid, for: userID, context: viewContext)
            NotificationCenter.default.post(name: .userCollectionsChanged, object: nil)
        } catch { print("❌ toggleCollection error: \(error.localizedDescription)") }
    }

    private func localizedName() -> String {
        return localization.localized(crop.name ?? "crop_no_name")
    }

    private func localizedDifficultyKey(_ rawKey: String) -> String {
        let raw = rawKey.lowercased()
        switch raw {
        case "crop_difficulty_very_easy": return localization.localized("crop_difficulty_very_easy")
        case "crop_difficulty_easy": return localization.localized("crop_difficulty_easy")
        case "crop_difficulty_medium": return localization.localized("crop_difficulty_medium")
        case "crop_difficulty_hard": return localization.localized("crop_difficulty_hard")
        default: return localization.localized(rawKey)
        }
    }

    private func difficultyColor(_ rawKey: String) -> Color {
        let raw = rawKey.lowercased()
        switch raw {
        case "crop_difficulty_very_easy": return .green
        case "crop_difficulty_easy": return .mint
        case "crop_difficulty_medium": return .orange
        case "crop_difficulty_hard": return .red
        default: return .gray
        }
    }

    private func seasonEmoji(for stored: String) -> String {
        let key = stored.lowercased()
        if key.contains("spring") { return "🌸" }
        if key.contains("summer") { return "☀️" }
        if key.contains("autumn") || key.contains("fall") { return "🍂" }
        if key.contains("winter") { return "❄️" }
        return "🗓"
    }

    private func isRecommendedNow() -> Bool {
        guard let stored = crop.recommendedSeasons as? [String], !stored.isEmpty else { return false }
        // Misma lógica que el recomendador y el calendario: respeta el hemisferio si hay latitud conocida.
        let currentSeason = "season_" + RecommendationHelper.currentSeasonKey(latitude: ClimateCache.load()?.latitude)
        return stored.contains(currentSeason)
    }
}
