// DesignSystem.swift
// Tokens del sistema de diseño de CosechiOs (Frutiger Aero) con variantes clara y oscura.
//
// Idea central: cada color se define UNA vez como color dinámico (UIColor con proveedor
// por trait). iOS lo resuelve en el momento de dibujar según el modo real de la vista
// (sistema o forzado con `.preferredColorScheme`), así que no hace falta que las vistas
// consulten el modo ni se vuelvan a evaluar cuando el usuario cambia el modo del sistema.

import SwiftUI
import UIKit

// MARK: - Colores dinámicos

extension UIColor {
    /// Crea un UIColor sRGB desde "RRGGBB" (con o sin #) y una opacidad aparte.
    convenience init(aeroHex hex: String, alpha: CGFloat = 1) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&value)
        let r = CGFloat((value >> 16) & 0xFF) / 255
        let g = CGFloat((value >> 8) & 0xFF) / 255
        let b = CGFloat(value & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}

extension Color {
    /// Color que cambia solo entre modo claro y oscuro.
    static func aero(light: String, dark: String,
                     lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(aeroHex: dark, alpha: darkAlpha)
                : UIColor(aeroHex: light, alpha: lightAlpha)
        })
    }
}

// MARK: - Paleta

/// Paleta única de la app. Los hex salen de los degradados que ya usaba el código.
enum AeroPalette {

    // Azules de marca (claro: 00A8FF / 00D4FF, oscuro: 005577 / 001F33)
    static let blueStart = Color.aero(light: "00A8FF", dark: "005577")
    static let blueEnd   = Color.aero(light: "00D4FF", dark: "001F33")

    /// Degradado de botones rellenos. Más profundo que `blueStart/End` para que el texto
    /// blanco se lea (el 00D4FF puro da poco contraste con blanco).
    static let buttonStart = Color.aero(light: "0088CC", dark: "0A6FA0")
    static let buttonEnd   = Color.aero(light: "00A8FF", dark: "0090D0")

    // Menta (acento) y verdes
    static let mint        = Color.aero(light: "00C37A", dark: "00B86B")
    static let greenLight  = Color.aero(light: "A8E063", dark: "3F8F2A")
    static let greenDark   = Color.aero(light: "56AB2F", dark: "1B4D14")

    // Fondo general de pantalla (claro: A1C4FD / C2E9FB / blanco, oscuro: 0A2239 / 001F33 / 000814)
    static let backgroundTop    = Color.aero(light: "A1C4FD", dark: "0A2239")
    static let backgroundMiddle = Color.aero(light: "C2E9FB", dark: "001F33")
    static let backgroundBottom = Color.aero(light: "FFFFFF", dark: "000814")

    // Texto
    static let textPrimary   = Color.aero(light: "0B1F33", dark: "FFFFFF")
    static let textSecondary = Color.aero(light: "3A4B5E", dark: "FFFFFF", darkAlpha: 0.84)
    static let textWarning = Color.aero(light: "9B3B17", dark: "FFB08A")
    static let textSuccess = Color.aero(light: "17643C", dark: "8BE2AD")
    static let textInverse   = Color.aero(light: "FFFFFF", dark: "000814")
    /// Texto de enlaces y botones secundarios (azul con contraste suficiente en ambos modos).
    static let textAccent    = Color.aero(light: "0070B8", dark: "4CC9FF")

    // Superficies (tarjetas y campos)
    static let cardTint   = Color.aero(light: "FFFFFF", dark: "FFFFFF", lightAlpha: 0.35, darkAlpha: 0.06)
    static let cardStroke = Color.aero(light: "FFFFFF", dark: "FFFFFF", lightAlpha: 0.85, darkAlpha: 0.16)
    static let cardShadow = Color.aero(light: "0B3A5E", dark: "000000", lightAlpha: 0.14, darkAlpha: 0.45)
    static let fieldFill   = Color.aero(light: "FFFFFF", dark: "FFFFFF", lightAlpha: 0.70, darkAlpha: 0.10)
    static let fieldStroke = Color.aero(light: "0070B8", dark: "FFFFFF", lightAlpha: 0.25, darkAlpha: 0.22)

    /// Capa sobre imágenes de fondo claras (welcome_background): transparente en claro,
    /// azul noche en oscuro para que el texto y los campos conserven contraste.
    static let imageScrim = Color.aero(light: "000814", dark: "000814", lightAlpha: 0, darkAlpha: 0.55)
    /// Fondo de barras de progreso.
    static let track = Color.aero(light: "0070B8", dark: "FFFFFF", lightAlpha: 0.15, darkAlpha: 0.18)
    /// Texto que va sobre fondos de imagen verdes (siempre claro, con sombra).
    static let onImage = Color.white

    // Estados
    static let success = Color.aero(light: "00A86B", dark: "2EDC9A")
    static let warning = Color.aero(light: "E08A00", dark: "FFB84D")
    static let danger  = Color.aero(light: "D93636", dark: "FF6B6B")

    // Degradados compuestos
    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [backgroundTop, backgroundMiddle, backgroundBottom],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var brandGradient: LinearGradient {
        LinearGradient(colors: [blueStart, blueEnd],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var buttonGradient: LinearGradient {
        LinearGradient(colors: [buttonStart, buttonEnd],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Fondo verde de la pantalla de bienvenida.
    static var greenGradient: LinearGradient {
        LinearGradient(colors: [greenLight, greenDark],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Tipografía

/// Tamaños semánticos que respetan Dynamic Type (estilos del sistema, diseño redondeado).
enum AeroFont {
    static let largeTitle = Font.system(.largeTitle, design: .rounded).weight(.bold)
    static let title      = Font.system(.title2, design: .rounded).weight(.bold)
    static let headline   = Font.system(.headline, design: .rounded)
    static let body       = Font.system(.body, design: .rounded)
    static let button     = Font.system(.subheadline, design: .rounded).weight(.semibold)
    static let caption    = Font.system(.caption, design: .rounded)
}

// MARK: - Medidas

enum AeroMetrics {
    static let cardRadius: CGFloat = 14
    static let controlRadius: CGFloat = 12
    static let fieldPadding: CGFloat = 12
    static let buttonVerticalPadding: CGFloat = 10
    static let buttonHorizontalPadding: CGFloat = 14
}

// MARK: - Modo de apariencia

/// Preferencia de apariencia elegida por el usuario. El valor de texto es el mismo que
/// ya se guarda en Core Data (`Config.theme`): "Auto", "Light" o "Dark".
enum AeroAppearance: String, CaseIterable {
    case auto = "Auto"
    case light = "Light"
    case dark = "Dark"

    /// `nil` = seguir el modo del sistema.
    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// Tolera valores desconocidos o vacíos (cuentan como "Auto").
    init(storedValue: String?) {
        self = AeroAppearance(rawValue: storedValue ?? "") ?? .auto
    }
}
