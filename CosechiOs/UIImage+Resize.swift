import UIKit

extension UIImage {
    /// Redimensiona manteniendo aspecto, con dimensión máxima
    /// No agranda imágenes pequeñas y trabaja en píxeles reales (escala 1): antes usaba la escala de la
    /// pantalla, así que "1024" eran 3072 px en un iPhone 3x.
    func resizeTo(maxDimension: CGFloat) -> UIImage {
        guard size.width > 0, size.height > 0 else { return self }
        let pixelWidth = size.width * scale, pixelHeight = size.height * scale
        if max(pixelWidth, pixelHeight) <= maxDimension && scale == 1 { return self }
        let aspect = size.width / size.height
        var newSize: CGSize
        if size.width > size.height {
            newSize = CGSize(width: maxDimension, height: maxDimension / aspect)
        } else {
            newSize = CGSize(width: maxDimension * aspect, height: maxDimension)
        }
        if max(pixelWidth, pixelHeight) <= maxDimension {
            newSize = CGSize(width: pixelWidth, height: pixelHeight)
        }
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        self.draw(in: CGRect(origin: .zero, size: newSize))
        let resized = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return resized ?? self
    }

    /// Corrige orientación (muy importante al traer fotos de cámara/galería)
    func fixedOrientation() -> UIImage {
        if imageOrientation == .up { return self }
        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        draw(in: CGRect(origin: .zero, size: size))
        let normalizedImage = UIGraphicsGetImageFromCurrentImageContext() ?? self
        UIGraphicsEndImageContext()
        return normalizedImage
    }
}

