import AppKit
import NaturalLanguage
import Translation

struct Language: Equatable {
    let id: String
    let name: String

    init(id: String) {
        self.id = id
        name = Locale.current.localizedString(forIdentifier: id) ?? id
    }

    var locale: Locale.Language { Locale.Language(identifier: id) }
}

enum Languages {
    private static let sourceKey = "SourceLanguage"
    private static let targetKey = "TargetLanguage"
    private static let detectKey = "DetectSourceLanguage"
    private static var supportedCache: [Language]?
    static let strategy: TranslationSession.Strategy = .lowLatency
    private static let separateRegionalModels: Set<String> = ["en-GB", "zh-TW"]

    static var detectSource: Bool {
        get { UserDefaults.standard.bool(forKey: detectKey) }
        set { UserDefaults.standard.set(newValue, forKey: detectKey) }
    }

    static func detect(in text: String) -> Language? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let code = recognizer.dominantLanguage?.rawValue else { return nil }
        return Language(id: Locale.Language(identifier: code).minimalIdentifier)
    }

    static var source: Language {
        get { Language(id: UserDefaults.standard.string(forKey: sourceKey) ?? "uk") }
        set { UserDefaults.standard.set(newValue.id, forKey: sourceKey) }
    }

    static var target: Language {
        get { Language(id: UserDefaults.standard.string(forKey: targetKey) ?? "en") }
        set { UserDefaults.standard.set(newValue.id, forKey: targetKey) }
    }

    static func supported() async -> [Language] {
        if let supportedCache { return supportedCache }
        var seen = Set<String>()
        let languages = await LanguageAvailability(preferredStrategy: strategy).supportedLanguages
            .map { baseLanguage($0) }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        supportedCache = languages
        return languages
    }

    private static func baseLanguage(_ language: Locale.Language) -> Language {
        let id = language.minimalIdentifier
        if separateRegionalModels.contains(id) || !id.contains("-") {
            return Language(id: id)
        }
        return Language(id: language.languageCode?.identifier ?? id)
    }

    static func installed() async -> [Language] {
        let all = await supported()
        let availability = LanguageAvailability(preferredStrategy: strategy)
        let candidates = [source, target, Language(id: "en")].filter { all.contains($0) }
        for anchor in candidates {
            var result = [Language]()
            for language in all where language != anchor {
                if await availability.status(from: language.locale, to: anchor.locale) == .installed {
                    result.append(language)
                }
            }
            if !result.isEmpty {
                return all.filter { $0 == anchor || result.contains($0) }
            }
        }
        return []
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
