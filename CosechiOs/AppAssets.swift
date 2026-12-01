import SwiftUI
import UIKit

/// Nombres de los imagesets de `Assets.xcassets` usados desde el código.
/// `scripts/check_assets.py` verifica en CI que cada nombre de aquí (y cada
/// `Image("...")` literal) exista en el catálogo.
enum AssetName {
    // Marca
    static let logo = "logo_cosechios"
    static let logoWordmark = "logo_cosechios_wordmark"
    static let launchBackground = "launch_background"   // incluye variante oscura
    static let welcomeBackground = "welcome_background"

    // Cultivos
    static let cropPlaceholder = "crop_placeholder"

    // Iconos de pestañas (template: toman el color del tab bar)
    static let tabDashboard = "tab_dashboard"
    static let tabMyCrops = "tab_mycrops"
    static let tabExplore = "tab_explore"
    static let tabTasks = "tab_tasks"
    static let tabProfile = "tab_profile"

    // Pantallas vacías
    static let emptyRecommendations = "empty_recommendations"
    static let emptyMyCrops = "empty_my_crops"
    static let emptyTasks = "empty_tasks"
    static let emptyAchievements = "empty_achievements"
    static let emptyNotifications = "empty_notifications"
    static let emptySearch = "empty_search"

    /// Nombre de imagen del cultivo, o `crop_placeholder` si no hay imagen válida.
    static func cropImage(_ name: String?) -> String {
        guard let name, !name.isEmpty, UIImage(named: name) != nil else { return cropPlaceholder }
        return name
    }
}

/// Fondo a pantalla completa con una imagen del catálogo. Se recorta al tamaño propuesto
/// para que `scaledToFill` no ensanche el contenedor.
struct AssetBackground: View {
    let name: String
    /// Capa opcional encima de la imagen (p. ej. `AeroPalette.imageScrim` para oscurecerla en modo oscuro).
    let scrim: Color
    init(_ name: String, scrim: Color = .clear) { self.name = name; self.scrim = scrim }

    var body: some View {
        Color.clear
            .overlay(Image(name).resizable().scaledToFill())
            .overlay(scrim)
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// Ilustración del catálogo o foto del cultivo dentro del espacio propuesto por la tarjeta.
struct CropArtwork: View {
    let crop: Crop
    var width: CGFloat? = nil
    let height: CGFloat
    var cornerRadius: CGFloat = 10

    private var artwork: Image {
        if let data = crop.imageData, let photo = UIImage(data: data) {
            return Image(uiImage: photo)
        }
        return Image(AssetName.cropImage(crop.imageName))
    }

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(AeroPalette.fieldFill)
            .frame(maxWidth: .infinity)
            .frame(width: width, height: height)
            .overlay {
                artwork.resizable().scaledToFit()
                    .padding(4)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .accessibilityHidden(true)
    }
}
