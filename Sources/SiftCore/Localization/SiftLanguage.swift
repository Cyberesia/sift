import Foundation

/// The interface language. "System" follows the Mac: French when French is the first preferred language.
///
/// Sift's copy is written as `tr("English", "Français")` next to the view that shows it, so a screen and
/// its translation are reviewed together. Adding a language means adding a case and an argument.
public enum SiftLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case english
    case french

    public var id: String { rawValue }

    public static let defaultsKey = "sift.uiLanguage"

    /// Each language names itself, so the picker stays readable whatever is selected.
    public var title: String {
        switch self {
        case .system: tr("Same as the Mac", "Comme le Mac")
        case .english: "English"
        case .french: "Français"
        }
    }

    public static var current: SiftLanguage {
        get { SiftLanguage(rawValue: SiftRuntime.defaults.string(forKey: defaultsKey) ?? "") ?? .system }
        set { SiftRuntime.defaults.set(newValue.rawValue, forKey: defaultsKey) }
    }

    public static var isFrench: Bool {
        switch current {
        case .french: return true
        case .english: return false
        case .system: return (Locale.preferredLanguages.first ?? "").lowercased().hasPrefix("fr")
        }
    }
}

extension SiftLanguage {
    /// For dates, counts and sizes shown inside a sentence, so "Ajouté le" is followed by a French date whatever the Mac's language is.
    public static var locale: Locale {
        let macIsFrench = Locale.current.language.languageCode?.identifier == "fr"
        if isFrench { return macIsFrench ? .current : Locale(identifier: "fr_FR") }
        return macIsFrench ? Locale(identifier: "en_\(Locale.current.region?.identifier ?? "US")") : .current
    }
}

extension Int {
    /// "12,345" in English, "12 345" in French.
    public var grouped: String { formatted(.number.locale(SiftLanguage.locale)) }
}

extension Int64 {
    /// "12.4 MB" in English, "12,4 Mo" in French.
    public var fileSize: String {
        let locale = SiftLanguage.locale
        if locale == .current { return ByteCountFormatter.string(fromByteCount: self, countStyle: .file) }
        return formatted(ByteCountFormatStyle(style: .file, locale: locale))
    }
}

/// French keeps the singular for 0 and 1: "0 fichier", "1 fichier", "2 fichiers".
public func frPlural(_ count: Int, _ one: String, _ many: String) -> String {
    abs(count) < 2 ? one : many
}

/// English or French copy, picked by the language in Settings.
public func tr(_ english: String, _ french: String) -> String {
    SiftLanguage.isFrench ? french : english
}
