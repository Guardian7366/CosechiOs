import Testing
import SwiftUI
import UIKit
@testable import CosechiOs

struct DesignSystemTests {

    /// Resuelve un color dinámico de SwiftUI para un modo concreto, como lo hace iOS al dibujar.
    private func rgba(_ color: Color, dark: Bool) -> [CGFloat] {
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let resolved = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b, a]
    }

    private func isClose(_ x: [CGFloat], _ y: [CGFloat]) -> Bool {
        zip(x, y).allSatisfy { abs($0 - $1) < 0.01 }
    }

    private func freshDefaults() -> UserDefaults {
        let name = "DesignSystemTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func dynamicColorResolvesDifferentlyPerMode() {
        let c = Color.aero(light: "FF0000", dark: "0000FF")
        #expect(isClose(rgba(c, dark: false), [1, 0, 0, 1]))
        #expect(isClose(rgba(c, dark: true), [0, 0, 1, 1]))
    }

    @Test func dynamicColorKeepsPerModeAlpha() {
        let c = Color.aero(light: "FFFFFF", dark: "FFFFFF", lightAlpha: 0.35, darkAlpha: 0.06)
        #expect(isClose(rgba(c, dark: false), [1, 1, 1, 0.35]))
        #expect(isClose(rgba(c, dark: true), [1, 1, 1, 0.06]))
    }

    @Test func paletteUsesCodePaletteInBothModes() {
        // Fondo claro A1C4FD y fondo oscuro 0A2239 (paleta original del código).
        #expect(isClose(rgba(AeroPalette.backgroundTop, dark: false),
                        [0xA1 / 255.0, 0xC4 / 255.0, 0xFD / 255.0, 1]))
        #expect(isClose(rgba(AeroPalette.backgroundTop, dark: true),
                        [0x0A / 255.0, 0x22 / 255.0, 0x39 / 255.0, 1]))
        #expect(isClose(rgba(AeroPalette.mint, dark: false),
                        [0, 0xC3 / 255.0, 0x7A / 255.0, 1]))
    }

    @Test func textIsDarkOnLightAndLightOnDark() {
        func luminance(_ c: [CGFloat]) -> CGFloat { 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2] }
        let onLight = luminance(rgba(AeroPalette.textPrimary, dark: false))
        let onDark = luminance(rgba(AeroPalette.textPrimary, dark: true))
        #expect(onLight < 0.2)
        #expect(onDark > 0.8)
    }

    @Test func appearanceMapsToColorScheme() {
        #expect(AeroAppearance(storedValue: "Auto").colorScheme == nil)
        #expect(AeroAppearance(storedValue: "Light").colorScheme == .light)
        #expect(AeroAppearance(storedValue: "Dark").colorScheme == .dark)
        #expect(AeroAppearance(storedValue: nil).colorScheme == nil)
        #expect(AeroAppearance(storedValue: "otra-cosa").colorScheme == nil)
    }

    @Test func themeModeIsRememberedAndNormalized() {
        let defaults = freshDefaults()
        let theme = AeroTheme(defaults: defaults)
        #expect(theme.mode == "Auto")
        #expect(theme.preferredColorScheme == nil)

        theme.mode = "Dark"
        #expect(theme.preferredColorScheme == .dark)

        // Una instancia nueva (otro arranque de la app) recuerda el modo.
        #expect(AeroTheme(defaults: defaults).mode == "Dark")

        theme.mode = "basura"
        #expect(theme.mode == "Auto")
        #expect(AeroTheme(defaults: defaults).mode == "Auto")
    }
}
