// FrutigerAeroUI.swift
// Componentes y estilos Frutiger Aero (listas para usar)
//

import SwiftUI

// MARK: - Theme manager (soft / neon)
public enum AeroVariant { case soft, neon }

/// Tema de la app. Los colores salen de `AeroPalette` (dinámicos claro/oscuro), así que
/// ya no dependen de `UITraitCollection.current` ni se quedan desfasados al cambiar el modo.
/// `mode` solo decide si se fuerza claro/oscuro (`preferredColorScheme`) o se sigue al sistema.
public final class AeroTheme: ObservableObject {
    static let modeDefaultsKey = "aeroThemeMode"

    @Published public var variant: AeroVariant = .soft

    /// "Auto", "Light" o "Dark". Se recuerda entre ejecuciones.
    @Published public var mode: String {
        didSet {
            // Un valor desconocido cuenta como "Auto". (Asignar dentro de didSet no lo re-dispara.)
            let normalized = AeroAppearance(storedValue: mode).rawValue
            if normalized != mode { mode = normalized }
            defaults.set(normalized, forKey: Self.modeDefaultsKey)
        }
    }

    private let defaults: UserDefaults

    /// - Parameter mode: si es `nil` se usa el modo guardado (o "Auto").
    public init(variant: AeroVariant = .soft, mode: String? = nil, defaults: UserDefaults = .standard) {
        self.variant = variant
        self.defaults = defaults
        self.mode = AeroAppearance(storedValue: mode ?? defaults.string(forKey: Self.modeDefaultsKey)).rawValue
    }

    /// Esquema a forzar en la raíz de la app; `nil` = seguir al sistema.
    public var preferredColorScheme: ColorScheme? {
        AeroAppearance(storedValue: mode).colorScheme
    }

    // Colores principales (dinámicos)
    public var primaryStart: Color { AeroPalette.blueStart }
    public var primaryEnd: Color { AeroPalette.blueEnd }
    public var accent: Color { AeroPalette.mint }
    public var mint: Color { AeroPalette.mint }

    // Fondo general de pantalla
    public var bgGradient: LinearGradient { AeroPalette.backgroundGradient }
    public var strongBgGradient: LinearGradient { AeroPalette.brandGradient }

    // Colores dinámicos para texto
    public var textPrimary: Color { AeroPalette.textPrimary }
    public var textSecondary: Color { AeroPalette.textSecondary }
    public var textInverse: Color { AeroPalette.textInverse }
}

// MARK: - Color hex initializer
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}

// MARK: - Background wrapper view (usa theme desde environmentObject)
public struct FrutigerAeroBackground<Content: View>: View {
    @EnvironmentObject var theme: AeroTheme
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        ZStack {
            theme.bgGradient
                .ignoresSafeArea()

            BubbleOverlay()
                .opacity(theme.variant == .neon ? 0.12 : 0.06)
                .ignoresSafeArea()

            LinearGradient(
                gradient: Gradient(colors: [
                    Color.white.opacity(0.0),
                    Color.black.opacity(0.02)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .blendMode(.overlay)

            content
                .accentColor(theme.accent)
        }
    }
}

// Helper para usar como modifier (pero cuidado con el orden de modifiers)
public extension View {
    func frutigerAeroBackground() -> some View {
        FrutigerAeroBackground { self }
    }
}

// MARK: - GlassCard: reusable card with glass effect
public struct GlassCard<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: AeroMetrics.cardRadius, style: .continuous)
        ZStack {
            shape
                .fill(.ultraThinMaterial)
                .background(shape.fill(AeroPalette.cardTint))
                .overlay(shape.stroke(AeroPalette.cardStroke, lineWidth: 1))

            content
                .padding()
        }
        .clipShape(shape)
        .shadow(color: AeroPalette.cardShadow, radius: 8, x: 0, y: 4)
    }
}

// MARK: - Button style for Aero look
/// Estilo de botón único de la app. `AeroButtonStyle(filled: false)` sigue funcionando.
public struct AeroButtonStyle: ButtonStyle {
    public enum Kind { case primary, secondary, destructive }

    var kind: Kind

    public init(filled: Bool = true) { self.kind = filled ? .primary : .secondary }
    public init(kind: Kind) { self.kind = kind }

    public func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: AeroMetrics.controlRadius, style: .continuous)
        configuration.label
            .font(AeroFont.button)
            .padding(.vertical, AeroMetrics.buttonVerticalPadding)
            .padding(.horizontal, AeroMetrics.buttonHorizontalPadding)
            .frame(maxWidth: .infinity)
            .background { fill(for: shape) }
            .foregroundColor(foreground)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .shadow(color: kind == .secondary ? .clear : AeroPalette.cardShadow,
                    radius: configuration.isPressed ? 2 : 6, x: 0, y: 4)
    }

    @ViewBuilder
    private func fill(for shape: RoundedRectangle) -> some View {
        switch kind {
        case .primary:
            shape.fill(AeroPalette.buttonGradient)
        case .destructive:
            shape.fill(AeroPalette.danger)
        case .secondary:
            shape.fill(AeroPalette.fieldFill)
                .overlay(shape.stroke(AeroPalette.fieldStroke, lineWidth: 1))
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary, .destructive: return .white
        case .secondary: return AeroPalette.textAccent
        }
    }
}

public extension ButtonStyle where Self == AeroButtonStyle {
    static var aeroPrimary: AeroButtonStyle { AeroButtonStyle(kind: .primary) }
    static var aeroSecondary: AeroButtonStyle { AeroButtonStyle(kind: .secondary) }
    static var aeroDestructive: AeroButtonStyle { AeroButtonStyle(kind: .destructive) }
}

// MARK: - Superficie de tarjeta para contenido que no usa GlassCard
public struct AeroSurface: ViewModifier {
    var cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content.background(
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(AeroPalette.cardTint))
                .overlay(shape.stroke(AeroPalette.cardStroke, lineWidth: 1))
                .shadow(color: AeroPalette.cardShadow, radius: 8, x: 0, y: 4)
        )
    }
}

public extension View {
    /// Fondo de tarjeta claro/oscuro (mismo aspecto que `GlassCard`).
    func aeroSurface(cornerRadius: CGFloat = AeroMetrics.cardRadius) -> some View {
        modifier(AeroSurface(cornerRadius: cornerRadius))
    }
}

// MARK: - Icon helper
public extension Image {
    func aeroIconStyle(size: CGFloat = 28) -> some View {
        self
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .shadow(color: Color.black.opacity(0.12), radius: 3, x: 0, y: 1)
    }
}

// MARK: - Decorative bubble overlay
public struct BubbleOverlay: View {
    @State private var anim = false
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Circle().fill(Color.white.opacity(0.06)).frame(width: min(w,h)*0.7).offset(x: -w*0.15, y: -h*0.35).blur(radius: 20)
                Circle().fill(Color.white.opacity(0.03)).frame(width: min(w,h)*0.5).offset(x: w*0.35, y: -h*0.1).blur(radius: 18)
                Circle().fill(Color.white.opacity(0.02)).frame(width: min(w,h)*0.4).offset(x: -w*0.4, y: h*0.4).blur(radius: 22)
            }
            .compositingGroup()
            .blendMode(.overlay)
            .animation(.easeInOut(duration: 6).repeatForever(autoreverses: true), value: anim)
            .onAppear { anim = true }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Small header component
public struct AeroHeader: View {
    @EnvironmentObject var theme: AeroTheme
    let title: String
    let subtitle: String?
    public init(_ title: String, subtitle: String? = nil) { self.title = title; self.subtitle = subtitle }
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title2).bold()
            if let s = subtitle { Text(s).font(.caption).foregroundColor(.secondary) }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - AeroTextField: estilo para campos de texto (se adapta a claro/oscuro)
public struct AeroTextField: ViewModifier {
    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: AeroMetrics.controlRadius, style: .continuous)
        content
            .font(AeroFont.body)
            .padding(AeroMetrics.fieldPadding)
            .background(shape.fill(AeroPalette.fieldFill))
            .overlay(shape.stroke(AeroPalette.fieldStroke, lineWidth: 1))
            .foregroundColor(AeroPalette.textPrimary)
            .tint(AeroPalette.textAccent)
            .shadow(color: AeroPalette.cardShadow.opacity(0.5), radius: 4, x: 0, y: 2)
    }
}

// ✅ Helper para aplicar fácilmente
public extension View {
    func aeroTextField() -> some View {
        self.modifier(AeroTextField())
    }
}

// MARK: - AeroIcon: estilo universal para iconos
public struct AeroIcon: ViewModifier {
    let size: CGFloat
    public func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: .regular))
            .shadow(color: Color.black.opacity(0.12), radius: 3, x: 0, y: 1)
    }
}

public extension View {
    func aeroIcon(size: CGFloat = 28) -> some View {
        self.modifier(AeroIcon(size: size))
    }
}

// ✅ Extensiones rápidas para textos adaptables
public extension View {
    func aeroTextPrimary(_ theme: AeroTheme) -> some View {
        self.foregroundColor(theme.textPrimary)
    }

    func aeroTextSecondary(_ theme: AeroTheme) -> some View {
        self.foregroundColor(theme.textSecondary)
    }

    func aeroTextInverse(_ theme: AeroTheme) -> some View {
        self.foregroundColor(theme.textInverse)
    }
}
