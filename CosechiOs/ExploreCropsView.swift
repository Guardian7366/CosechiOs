// ExploreCropsView.swift
import SwiftUI
import CoreData

struct ExploreCropsView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var theme: AeroTheme

    @State private var searchText = ""
    @State private var selectedCategoryKey: String? = nil

    @FetchRequest(
        entity: Crop.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Crop.name, ascending: true)],
        animation: .default
    ) private var crops: FetchedResults<Crop>

    // Espaciado configurable
    private let horizontalPadding: CGFloat = 16
    private let interItemSpacing: CGFloat = 16
    private let columnsCount: Int = 2

    var body: some View {
        FrutigerAeroBackground {
            VStack(spacing: 16) {
                // 📌 Filtros
                GlassCard {
                    FilterMenuView(selectedCategoryKey: $selectedCategoryKey)
                        .environmentObject(theme)
                }
                .padding(.horizontal)
                .frame(maxWidth: 220)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(localization.localized("filter_category")))
                .accessibilityValue(
                    Text(selectedCategoryKey != nil
                         ? localization.localized(selectedCategoryKey!)
                         : localization.localized("filter_all"))
                )

                // 📌 Catálogo de cultivos
                ScrollView {
                    // Columnas flexibles: se adaptan a iPad, multitarea y rotación sin leer el tamaño de pantalla.
                    let gridColumns: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: interItemSpacing), count: columnsCount)

                    if filteredCrops.isEmpty {
                        VStack(spacing: 8) {
                            Image(AssetName.emptySearch)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 200, maxHeight: 200)
                                .accessibilityHidden(true)
                            Text("explore_no_results")
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                    }

                    LazyVGrid(columns: gridColumns, spacing: interItemSpacing) {
                        ForEach(filteredCrops, id: \.objectID) { crop in
                            NavigationLink(destination: CropDetailView(crop: crop)
                                            .environment(\.managedObjectContext, viewContext)
                            ) {
                                CropCardView(crop: crop)
                                    .environmentObject(theme)
                                    .frame(maxWidth: .infinity)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 6)
                        }
                    }
                    .padding(.horizontal, horizontalPadding)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(localization.localized("menu_explore"))
                        .aeroTextPrimary(theme)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.35))
                        .cornerRadius(6)
                        .shadow(color: .black.opacity(0.7), radius: 3, x: 0, y: 1)
                        .font(.headline)
                        .accessibilityHidden(true)
                }
            }
            .searchable(
                text: $searchText,
                prompt: Text(localization.localized("search_crops"))
            )
            .accessibilityLabel(Text(localization.localized("search_crops")))
            .accessibilityHint(Text(localization.localized("search_crops_hint")))
        }
    }

    private var filteredCrops: [Crop] {
        crops.filter { crop in
            let matchCategory = selectedCategoryKey == nil || (crop.category == selectedCategoryKey)
            let displayName = localization.localized(crop.name ?? "")
            let matchSearch = searchText.isEmpty || displayName.localizedCaseInsensitiveContains(searchText)
            return matchCategory && matchSearch
        }
    }
}

// MARK: - Filtro de categorías
private struct FilterMenuView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Binding var selectedCategoryKey: String?
    @EnvironmentObject var theme: AeroTheme

    var body: some View {
        HStack {
            Menu {
                Button { selectedCategoryKey = nil } label: {
                    Text(localization.localized("filter_all"))
                        .aeroTextPrimary(theme)
                }
                .accessibilityLabel(Text(localization.localized("filter_all")))

                Button { selectedCategoryKey = "category_vegetable" } label: {
                    Text(localization.localized("filter_vegetable"))
                        .aeroTextPrimary(theme)
                }
                .accessibilityLabel(Text(localization.localized("filter_vegetable")))

                Button { selectedCategoryKey = "category_herb" } label: {
                    Text(localization.localized("filter_herb"))
                        .aeroTextPrimary(theme)
                }
                .accessibilityLabel(Text(localization.localized("filter_herb")))

                Button { selectedCategoryKey = "category_fruit" } label: {
                    Text(localization.localized("filter_fruit"))
                        .aeroTextPrimary(theme)
                }
                .accessibilityLabel(Text(localization.localized("filter_fruit")))
            } label: {
                Label {
                    if let key = selectedCategoryKey {
                        Text(localization.localized(key))
                            .aeroTextPrimary(theme)
                    } else {
                        Text(localization.localized("filter_category"))
                            .aeroTextPrimary(theme)
                    }
                } icon: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(Color.green.opacity(0.35))
                .cornerRadius(6)
                .shadow(color: .black.opacity(0.5), radius: 2, x: 0, y: 1)
            }
            .accessibilityLabel(Text(localization.localized("filter_category")))
            .accessibilityHint(Text(localization.localized("filter_change_category")))
            Spacer()
        }
    }
}

// MARK: - Tarjeta de cultivo
private struct CropCardView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    let crop: Crop
    @EnvironmentObject var theme: AeroTheme

    var body: some View {
        GlassCard {
            VStack(spacing: 8) {
                CropArtwork(crop: crop, height: 100)

                Text(localization.localized(crop.name ?? "crop_no_name"))
                    .font(.headline)
                    .aeroTextPrimary(theme)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.4))
                    .cornerRadius(4)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)

                if let category = crop.category {
                    Text(localization.localized(category))
                        .font(.caption)
                        .aeroTextSecondary(theme)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.green.opacity(0.35))
                        .cornerRadius(3)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 110, alignment: .topLeading)
            .padding(8)
        }
    }
}
