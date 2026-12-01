import Foundation

final class LocalizationHelper {
    static let shared = LocalizationHelper()

    private static let bundles: [String: Bundle] = ["es", "en"].reduce(into: [:]) { bundles, code in
        if let url = Bundle.main.url(forResource: code, withExtension: "lproj"),
           let bundle = Bundle(url: url) {
            bundles[code] = bundle
        }
    }

    private let language: String?

    init(language: String? = nil) {
        self.language = language
    }

    var locale: Locale {
        Locale(identifier: language ?? UserDefaults.standard.string(forKey: "appLanguage") ?? "es")
    }

    func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: localized(key), locale: locale, arguments: arguments)
    }

    func count(_ key: String, _ value: Int) -> String {
        format(value == 1 ? "\(key)_one" : key, value)
    }

    /// Devuelve el texto traducido según el `appLanguage` (no el idioma del sistema).
    func localized(_ key: String, comment: String = "") -> String {
        let lang = locale.language.languageCode?.identifier ?? "es"
        guard let bundle = Self.bundles[lang] else {
            return NSLocalizedString(key, comment: comment) // fallback
        }
        return NSLocalizedString(key, tableName: nil, bundle: bundle, value: key, comment: comment)
    }
}

extension Date {
    /// Fecha con el idioma elegido en la app (no con el del sistema).
    func appFormatted(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> String {
        let lang = UserDefaults.standard.string(forKey: "appLanguage") ?? "es"
        return self.formatted(Date.FormatStyle(date: date, time: time, locale: Locale(identifier: lang)))
    }
}
