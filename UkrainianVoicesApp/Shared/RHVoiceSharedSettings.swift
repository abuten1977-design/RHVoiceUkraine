import Foundation

enum RHVoiceSharedSettings {
    static let legacyAppGroupID = "group.rhvoice.UkrainianVoices.shared"
    #if os(macOS)
    static let appGroupID = "5NNZPP8CRR.group.rhvoice.UkrainianVoices.shared"
    #else
    static let appGroupID = "group.rhvoice.UkrainianVoices.shared"
    #endif
    static let snapshotFileName = "SharedSettingsSnapshot.json"

    static let enabledVoiceIdentifiersKey = "enabledVoiceIdentifiers"
    static let selectedVoiceIdentifierKey = "selectedVoiceIdentifier"
    static let rateKey = "rate"
    static let volumeKey = "volume"
    static let speedMultiplierKey = "speedMultiplier"
    // Legacy `<break time>` мілісекунди (build ≤225) — двигун їх ніколи не
    // читав (RHVoice 1.16 розбирає лише strength), лишено тільки для міграції
    // старих значень у sentencePauseStrengthKey.
    static let sentencePauseKey = "sentencePause"
    static let sentencePauseStrengthKey = "sentencePauseStrength"
    static let wordGapKey = "wordGap"
    static let pitchKey = "pitch"
    // Opt-in запис прочитаного тексту в RHVoiceDebug.log у Release-збірках
    // (діагностика дат/чисел на пристроях без кабеля). За замовчуванням вимкнено.
    static let extendedDiagnosticsKey = "extendedDiagnostics"
    // «Читати дати словами»: увімкнено за замовчуванням; вимкнено — повні дати
    // лишаються цифрами (build 189). Відсутність ключа = true.
    static let datesAsWordsKey = "datesAsWords"
    static let timeAsWordsKey = "timeAsWords"
    // «Розгортати скорочення»: відсутність ключа = увімкнено. Це окрема
    // зручність, не пов'язана з записом часу через двокрапку.
    static let abbreviationsAsWordsKey = "abbreviationsAsWords"
    // Обробка телефонів увімкнена за замовчуванням. Режим `groups` читає
    // кожну групу як число, `digits` зберігає старе читання по цифрах.
    static let phoneNumberProcessingKey = "phoneNumberProcessing"
    static let phoneNumberReadingModeKey = "phoneNumberReadingMode"
    static let abbreviationDictionaryEnabledKey = "abbreviationDictionaryEnabled"
    // «Читати дроби словами»: 1/2 -> «одна друга». Увімкнено за замовчуванням.
    // Вимкнено — коса риска читається як раніше, словом «дріб».
    // Рішення 28.09.2026: потрібен окремий вимикач, бо коса риска
    // не завжди дріб (навчальний рік 2024/2025, розмір такту 3/4, адреса 12/3).
    static let slashFractionsAsWordsKey = "slashFractionsAsWords"
    static let settingsChangedNotificationName = "com.rhvoice.UkrainianVoices.sharedSettingsChanged"
    static let personalDictionaryChangedNotificationName = "com.rhvoice.UkrainianVoices.personalDictionaryChanged"
    static let abbreviationDictionaryChangedNotificationName = "com.rhvoice.UkrainianVoices.abbreviationDictionaryChanged"

    static let defaultVoiceIdentifier = "com.rhvoice.UkrainianVoices.anatol"
    static var defaultEnabledVoiceIdentifiers: Set<String> {
        Set(voiceCatalog.map(\.identifier))
    }

    /// Вбудовані голоси (дані в бандлі). Завантажені голоси інших мов
    /// додаються динамічно — див. voiceCatalog.
    static let builtInVoiceCatalog: [RHVoiceVoiceDescriptor] = [
        .init(name: "Anatol", identifier: "com.rhvoice.UkrainianVoices.anatol", language: "uk-UA", profileName: "Anatol", sampleText: "Привіт! Це тест голосу Анатол."),
        .init(name: "Marianna", identifier: "com.rhvoice.UkrainianVoices.marianna", language: "uk-UA", profileName: "Marianna", sampleText: "Привіт! Це тест голосу Маріанна."),
        .init(name: "Natalia", identifier: "com.rhvoice.UkrainianVoices.natalia", language: "uk-UA", profileName: "Natalia", sampleText: "Привіт! Це тест голосу Наталія."),
        .init(name: "Volodymyr", identifier: "com.rhvoice.UkrainianVoices.volodymyr", language: "uk-UA", profileName: "Volodymyr", sampleText: "Привіт! Це тест голосу Володимир."),
        .init(name: "Iryna", identifier: "com.rhvoice.UkrainianVoices.iryna", language: "uk-UA", profileName: "Iryna", sampleText: "Привіт! Це тест голосу Ірина."),
        .init(name: "IrynaNova", identifier: "com.rhvoice.UkrainianVoices.irynanova", language: "uk-UA", profileName: "IrynaNova", sampleText: "Привіт! Це тест голосу Ірина Нова."),
        .init(name: "IrynaPro", identifier: "com.rhvoice.UkrainianVoices.irynapro", language: "uk-UA", profileName: "IrynaPro", sampleText: "Привіт! Це тест голосу Ірина Про."),
        .init(name: "IrynaPro2", identifier: "com.rhvoice.UkrainianVoices.irynapro2", language: "uk-UA", profileName: "IrynaPro2", sampleText: "Привіт! Це тест голосу Ірина Про два.")
    ]

    /// Повний каталог: вбудовані + завантажені. Перше звернення чекає перший
    /// скан кеша (обмежено таймаутом — інакше система/extension отримує список
    /// без завантажених голосів), далі — лише кешоване значення без I/O.
    static var voiceCatalog: [RHVoiceVoiceDescriptor] {
        builtInVoiceCatalog + RHVoiceDownloadedVoicesCache.shared.currentVoicesEnsuringFirstLoad()
    }
}

enum RHVoicePhoneNumberReadingMode: String, CaseIterable {
    case groups
    case digits
}

/// SSML `<break>` strength as the bundled RHVoice 1.16 engine actually reads
/// it: it parses only the `strength` attribute and ignores `time` entirely
/// (RHVoiceCore/RHVoice/src/include/core/ssml.hpp:345-362,
/// break_handler::enter). `.none` means "emit no `<break>` at all" — there is
/// no `strength="none"` tag.
///
/// ФАКТ (збірка 226): у UI лишились тільки ДВА положення, не чотири.
/// `weak`/`x-weak` дають `break_default` (`ssml.hpp:351-354`), яке
/// `language::get_word_break` (`core/language.cpp:1399-1415`) не повертає
/// взагалі — рішення йде дереву `phrasing_dtree`, тобто ефект НІЧИМ не
/// відрізняється від відсутності тега. Це положення видалено обґрунтовано.
///
/// «Довга» (`strong`/`x-strong` → `break_sentence`, `ssml.hpp:357-360`) видалено
/// НЕ з цієї причини. ВИПРАВЛЕНО (збірка 226): попередній висновок, що
/// `document::add_break` на `break_sentence` (`core/document.hpp:434-438`)
/// «обриває речення без паузи», був НЕВІРНИЙ. `add_break` дійсно викликає лише
/// `finish_sentence()` і сам не створює команду паузи — але наступний текст
/// після цього стає НОВИМ реченням, а `language::insert_pauses`
/// (`core/language.cpp:1827-1838`) ставить сегмент `pau` на початок і кінець
/// КОЖНОГО речення. Тобто «Довга» таки дає паузу — таку саму, як після крапки,
/// лише ціною штучного розриву речення. Положення знято ДО ЗАМІРУ на слуху, а
/// не тому що воно не працює; повертати в UI цим заходом не будемо (потрібен
/// замір), але коментар більше не тримає невірний ВИСНОВОК як ФАКТ.
///
/// Лишається один задокументований робочий рівень — `medium` (`break_phrase`).
enum RHVoicePauseStrength: String, Codable, CaseIterable, Hashable {
    case none
    case medium

    var displayName: String {
        switch self {
        case .none: return NSLocalizedString("Немає", comment: "")
        case .medium: return NSLocalizedString("Звичайна", comment: "")
        }
    }

    /// SSML `strength` attribute value, or nil when no `<break>` should be emitted.
    var ssmlValue: String? {
        switch self {
        case .none: return nil
        case .medium: return "medium"
        }
    }

    /// Legacy `<break time>` millisecond value written ONLY for rollback safety:
    /// builds ≤225 read `sentencePause` as a required key, and this project has
    /// already rolled back to a previous build once. This build itself never
    /// reads this key back for its OWN settings — it always has a real
    /// `sentencePauseStrength` to write — but it does read a build-≤225 user's
    /// existing value once, to migrate it (see `resolved(from:...)` and
    /// `RHVoiceSpeechSettings.init(from:)` below).
    var legacyMilliseconds: Double {
        switch self {
        case .none: return 0
        case .medium: return 200
        }
    }

    /// Reads a strength from `key`, falling back to migrating a legacy
    /// `<break time>` millisecond value at `legacyMillisecondsKey` if present,
    /// falling back to `fallback` if neither key is present.
    ///
    /// The migration is NOT "any legacy value means no pause": `ssml.hpp:345`
    /// sets `break_strength strength=break_phrase` BEFORE reading the
    /// `strength` attribute, so build ≤225's `<break time='…ms'/>` — which
    /// never set `strength` — already produced a real `break_phrase` pause;
    /// only the requested millisecond duration was ignored. A user who had
    /// raised that old slider above zero had a working pause and must keep
    /// one (`.medium`); only an old value of exactly 0 (pause switched off)
    /// migrates to `.none`.
    static func resolved(from defaults: UserDefaults?, key: String, legacyMillisecondsKey: String, fallback: RHVoicePauseStrength) -> RHVoicePauseStrength {
        if let raw = defaults?.string(forKey: key), let strength = RHVoicePauseStrength(rawValue: raw) {
            return strength
        }
        if let legacyMilliseconds = defaults?.object(forKey: legacyMillisecondsKey) as? Double {
            return legacyMilliseconds > 0 ? .medium : .none
        }
        return fallback
    }
}

enum RHVoiceDarwinNotifications {
    static func post(_ name: String) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(name as CFString),
            nil,
            nil,
            true
        )
    }

    static func notifySharedSettingsChanged() {
        post(RHVoiceSharedSettings.settingsChangedNotificationName)
    }

    static func notifyPersonalDictionaryChanged() {
        post(RHVoiceSharedSettings.personalDictionaryChangedNotificationName)
    }

    static func notifyAbbreviationDictionaryChanged() {
        post(RHVoiceSharedSettings.abbreviationDictionaryChangedNotificationName)
    }
}

enum RHVoiceMacAppGroupMigration {
    static func migrateIfNeeded(log: (String) -> Void = { NSLog("%@", $0) }) {
        #if os(macOS)
        guard RHVoiceSharedSettings.appGroupID != RHVoiceSharedSettings.legacyAppGroupID else { return }

        let fileManager = FileManager.default
        guard let newContainer = fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: RHVoiceSharedSettings.appGroupID
        ) else {
            log("APPGROUP_MIGRATION skipped: new container unavailable")
            return
        }

        guard let oldContainer = fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: RHVoiceSharedSettings.legacyAppGroupID
        ) else {
            log("APPGROUP_MIGRATION skipped: legacy container unavailable")
            return
        }

        let entries: [(String, Bool)] = [
            (RHVoiceSharedSettings.snapshotFileName, false),
            ("user_dictionary.txt", false),
            ("user_dictionary_meta.json", false),
            ("abbreviation_dictionary.txt", false),
            ("RHVoiceConfig", true)
        ]

        do {
            try fileManager.createDirectory(at: newContainer, withIntermediateDirectories: true)
        } catch {
            log("APPGROUP_MIGRATION failed: cannot create new container directory: \(error.localizedDescription)")
            return
        }

        var copied = [String]()
        for entry in entries {
            let source = oldContainer.appendingPathComponent(entry.0, isDirectory: entry.1)
            let target = newContainer.appendingPathComponent(entry.0, isDirectory: entry.1)
            guard fileManager.fileExists(atPath: source.path) else { continue }
            guard !fileManager.fileExists(atPath: target.path) else { continue }
            do {
                try fileManager.copyItem(at: source, to: target)
                copied.append(entry.0)
            } catch {
                log("APPGROUP_MIGRATION copy failed item=\(entry.0): \(error.localizedDescription)")
            }
        }

        if copied.isEmpty {
            log("APPGROUP_MIGRATION finished: no legacy files found")
        } else {
            log("APPGROUP_MIGRATION finished: copied \(copied.joined(separator: ","))")
        }
        #endif
    }
}

struct RHVoiceVoiceDescriptor: Codable, Hashable, Identifiable {
    let name: String
    let identifier: String
    let language: String
    let profileName: String
    let sampleText: String

    var id: String { identifier }
}

struct RHVoiceSpeechSettings: Codable, Equatable {
    var rate: Double
    var volume: Double
    var speedMultiplier: Double
    var sentencePauseStrength: RHVoicePauseStrength
    var wordGap: Double
    var pitch: Double
    /// Per-voice loudness multiplier set in the app (1.0 = unchanged).
    /// Separate from `volume`, which is kept neutral because VoiceOver owns
    /// system volume; a new key means stale pre-May `volume` values can never
    /// come back. The extension multiplies VoiceOver's volume by this value.
    var voiceVolume: Double

    init(rate: Double, volume: Double, speedMultiplier: Double, sentencePauseStrength: RHVoicePauseStrength, wordGap: Double, pitch: Double, voiceVolume: Double = 1.0) {
        self.rate = rate
        self.volume = volume
        self.speedMultiplier = speedMultiplier
        self.sentencePauseStrength = sentencePauseStrength
        self.wordGap = wordGap
        self.pitch = pitch
        self.voiceVolume = voiceVolume
    }

    private enum CodingKeys: String, CodingKey {
        case rate, volume, speedMultiplier, sentencePauseStrength, sentencePause, wordGap, pitch, voiceVolume
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rate            = try c.decode(Double.self, forKey: .rate)
        volume          = try c.decode(Double.self, forKey: .volume)
        speedMultiplier = try c.decode(Double.self, forKey: .speedMultiplier)
        // Builds ≤225 wrote this exact JSON snapshot file (schemaVersion 1) with
        // a `sentencePause` millisecond value and no `sentencePauseStrength` key
        // at all, so THIS is the path a real upgrading user's pause setting
        // migrates through, not just `RHVoicePauseStrength.resolved` below.
        // `ssml.hpp:345` defaults to `break_phrase` before reading `strength`,
        // so that old `<break time='…ms'/>` (never had a `strength` attribute)
        // already produced a real pause — only its requested duration was
        // ignored. A nonzero legacy value must migrate to `.medium`, not silently
        // to `.none`; a clean install (neither key present) still defaults to
        // `.none`, same as before.
        if let strength = try? c.decode(RHVoicePauseStrength.self, forKey: .sentencePauseStrength) {
            sentencePauseStrength = strength
        } else if let legacyMilliseconds = try? c.decode(Double.self, forKey: .sentencePause) {
            sentencePauseStrength = legacyMilliseconds > 0 ? .medium : .none
        } else {
            sentencePauseStrength = .none
        }
        wordGap         = (try? c.decode(Double.self, forKey: .wordGap)) ?? 0.0
        pitch           = (try? c.decode(Double.self, forKey: .pitch)) ?? 1.0
        // Optional: snapshots written by builds without this key decode to 1.0.
        voiceVolume     = (try? c.decode(Double.self, forKey: .voiceVolume)) ?? 1.0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(rate, forKey: .rate)
        try c.encode(volume, forKey: .volume)
        try c.encode(speedMultiplier, forKey: .speedMultiplier)
        try c.encode(sentencePauseStrength, forKey: .sentencePauseStrength)
        // Rollback safety only (see `RHVoicePauseStrength.legacyMilliseconds`):
        // builds ≤225 require this key to be present and never read it back here.
        try c.encode(sentencePauseStrength.legacyMilliseconds, forKey: .sentencePause)
        try c.encode(wordGap, forKey: .wordGap)
        try c.encode(pitch, forKey: .pitch)
        try c.encode(voiceVolume, forKey: .voiceVolume)
    }

    static let recommended = RHVoiceSpeechSettings(
        rate: 0.5,
        volume: 1.0,
        speedMultiplier: 1.0,
        sentencePauseStrength: .none,
        wordGap: 0.0,
        pitch: 1.0
    )
}

struct RHVoicePerVoiceSettings: Codable, Equatable {
    var useCustomSettings: Bool
    var settings: RHVoiceSpeechSettings

    static func inherited(from settings: RHVoiceSpeechSettings) -> RHVoicePerVoiceSettings {
        RHVoicePerVoiceSettings(useCustomSettings: true, settings: settings)
    }
}

struct RHVoiceSharedSettingsSnapshot: Codable, Equatable {
    var schemaVersion: Int
    var revision: Int
    var updatedAt: Date
    var voiceCatalog: [RHVoiceVoiceDescriptor]
    var enabledVoiceIdentifiers: [String]
    var selectedVoiceIdentifier: String
    var generalSettings: RHVoiceSpeechSettings
    var perVoiceSettings: [String: RHVoicePerVoiceSettings]

    static func initial() -> RHVoiceSharedSettingsSnapshot {
        let general = RHVoiceSpeechSettings.recommended
        return RHVoiceSharedSettingsSnapshot(
            schemaVersion: 1,
            revision: 1,
            updatedAt: Date(),
            voiceCatalog: RHVoiceSharedSettings.voiceCatalog,
            enabledVoiceIdentifiers: Array(RHVoiceSharedSettings.defaultEnabledVoiceIdentifiers).sorted(),
            selectedVoiceIdentifier: RHVoiceSharedSettings.defaultVoiceIdentifier,
            generalSettings: general,
            perVoiceSettings: Dictionary(
                uniqueKeysWithValues: RHVoiceSharedSettings.voiceCatalog.map {
                    ($0.identifier, RHVoicePerVoiceSettings.inherited(from: general))
                }
            )
        )
    }

    func effectiveSettings(for identifier: String) -> RHVoiceSpeechSettings {
        guard let override = perVoiceSettings[identifier], override.useCustomSettings else {
            return generalSettings
        }
        return override.settings
    }
}

enum RHVoiceSharedSettingsStore {
    static func loadSnapshot() -> RHVoiceSharedSettingsSnapshot {
        if let snapshot = loadSnapshotFromFile() {
            return snapshot
        }
        return loadSnapshotFromLegacyDefaults()
    }

    static func saveSnapshot(_ snapshot: RHVoiceSharedSettingsSnapshot) throws {
        let data = try JSONEncoder.rhvoiceEncoder.encode(snapshot)
        if let fileURL = snapshotFileURL() {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true,
                attributes: nil
            )
            try data.write(to: fileURL, options: [.atomic])
            // 18.09.2026: знімок налаштувань читає розширення, і читає його
            // ПЕРЕД кожною фразою — зокрема на екрані блокування після
            // перезавантаження. Без зняття захисту читання там зривається, і
            // налаштування мовчки відкочуються на другу копію (ключі).
            // Best-effort: якщо зняти не вдалось, збереження все одно відбулось.
            #if os(iOS)
            try? (fileURL as NSURL).setResourceValue(FileProtectionType.none, forKey: .fileProtectionKey)
            #endif
        }

        // Keep old keys in sync during migration so existing extension/app builds still read the same values.
        if let defaults = sharedDefaults() {
            defaults.set(snapshot.enabledVoiceIdentifiers, forKey: RHVoiceSharedSettings.enabledVoiceIdentifiersKey)
            defaults.set(snapshot.selectedVoiceIdentifier, forKey: RHVoiceSharedSettings.selectedVoiceIdentifierKey)
            defaults.set(snapshot.generalSettings.rate, forKey: RHVoiceSharedSettings.rateKey)
            defaults.set(snapshot.generalSettings.volume, forKey: RHVoiceSharedSettings.volumeKey)
            defaults.set(snapshot.generalSettings.speedMultiplier, forKey: RHVoiceSharedSettings.speedMultiplierKey)
            defaults.set(snapshot.generalSettings.sentencePauseStrength.rawValue, forKey: RHVoiceSharedSettings.sentencePauseStrengthKey)
            // Rollback safety only — see `RHVoicePauseStrength.legacyMilliseconds`.
            defaults.set(snapshot.generalSettings.sentencePauseStrength.legacyMilliseconds, forKey: RHVoiceSharedSettings.sentencePauseKey)
            defaults.set(snapshot.generalSettings.wordGap, forKey: RHVoiceSharedSettings.wordGapKey)
            defaults.set(snapshot.generalSettings.pitch, forKey: RHVoiceSharedSettings.pitchKey)

            // Also save per-voice settings so extension can read them from UserDefaults fallback
            for (identifier, perVoice) in snapshot.perVoiceSettings {
                let prefix = "voiceSettings.\(identifier)"
                defaults.set(perVoice.useCustomSettings, forKey: "\(prefix).useCustomSettings")
                defaults.set(perVoice.settings.rate, forKey: "\(prefix).rate")
                defaults.set(perVoice.settings.volume, forKey: "\(prefix).volume")
                defaults.set(perVoice.settings.speedMultiplier, forKey: "\(prefix).speedMultiplier")
                defaults.set(perVoice.settings.sentencePauseStrength.rawValue, forKey: "\(prefix).sentencePauseStrength")
                // Rollback safety only — see `RHVoicePauseStrength.legacyMilliseconds`.
                defaults.set(perVoice.settings.sentencePauseStrength.legacyMilliseconds, forKey: "\(prefix).sentencePause")
                defaults.set(perVoice.settings.wordGap, forKey: "\(prefix).wordGap")
                defaults.set(perVoice.settings.pitch, forKey: "\(prefix).pitch")
                defaults.set(perVoice.settings.voiceVolume, forKey: "\(prefix).voiceVolume")
            }
        }

        RHVoiceDarwinNotifications.notifySharedSettingsChanged()
    }

    private static func loadSnapshotFromFile() -> RHVoiceSharedSettingsSnapshot? {
        guard let fileURL = snapshotFileURL(),
              let data = try? Data(contentsOf: fileURL) else {
            return nil
        }
        return try? JSONDecoder.rhvoiceDecoder.decode(RHVoiceSharedSettingsSnapshot.self, from: data)
    }

    private static func loadSnapshotFromLegacyDefaults() -> RHVoiceSharedSettingsSnapshot {
        let defaults = sharedDefaults()
        let general = RHVoiceSpeechSettings(
            rate: defaults?.object(forKey: RHVoiceSharedSettings.rateKey) as? Double ?? RHVoiceSpeechSettings.recommended.rate,
            volume: defaults?.object(forKey: RHVoiceSharedSettings.volumeKey) as? Double ?? RHVoiceSpeechSettings.recommended.volume,
            speedMultiplier: defaults?.object(forKey: RHVoiceSharedSettings.speedMultiplierKey) as? Double ?? RHVoiceSpeechSettings.recommended.speedMultiplier,
            sentencePauseStrength: RHVoicePauseStrength.resolved(
                from: defaults,
                key: RHVoiceSharedSettings.sentencePauseStrengthKey,
                legacyMillisecondsKey: RHVoiceSharedSettings.sentencePauseKey,
                fallback: RHVoiceSpeechSettings.recommended.sentencePauseStrength
            ),
            wordGap: defaults?.object(forKey: RHVoiceSharedSettings.wordGapKey) as? Double ?? RHVoiceSpeechSettings.recommended.wordGap,
            pitch: defaults?.object(forKey: RHVoiceSharedSettings.pitchKey) as? Double ?? RHVoiceSpeechSettings.recommended.pitch
        )
        let enabled = defaults?.stringArray(forKey: RHVoiceSharedSettings.enabledVoiceIdentifiersKey)
            ?? Array(RHVoiceSharedSettings.defaultEnabledVoiceIdentifiers)
        let selected = defaults?.string(forKey: RHVoiceSharedSettings.selectedVoiceIdentifierKey)
            ?? RHVoiceSharedSettings.defaultVoiceIdentifier

        return RHVoiceSharedSettingsSnapshot(
            schemaVersion: 1,
            revision: 1,
            updatedAt: Date(),
            voiceCatalog: RHVoiceSharedSettings.voiceCatalog,
            enabledVoiceIdentifiers: enabled,
            selectedVoiceIdentifier: selected,
            generalSettings: general,
            perVoiceSettings: Dictionary(
                uniqueKeysWithValues: RHVoiceSharedSettings.voiceCatalog.map { descriptor in
                    let prefix = "voiceSettings.\(descriptor.identifier)"
                    let custom = defaults?.object(forKey: "\(prefix).useCustomSettings") as? Bool ?? true
                    let settings = RHVoiceSpeechSettings(
                        rate: defaults?.object(forKey: "\(prefix).rate") as? Double ?? general.rate,
                        volume: defaults?.object(forKey: "\(prefix).volume") as? Double ?? general.volume,
                        speedMultiplier: defaults?.object(forKey: "\(prefix).speedMultiplier") as? Double ?? general.speedMultiplier,
                        sentencePauseStrength: RHVoicePauseStrength.resolved(
                            from: defaults,
                            key: "\(prefix).sentencePauseStrength",
                            legacyMillisecondsKey: "\(prefix).sentencePause",
                            fallback: general.sentencePauseStrength
                        ),
                        wordGap: defaults?.object(forKey: "\(prefix).wordGap") as? Double ?? general.wordGap,
                        pitch: defaults?.object(forKey: "\(prefix).pitch") as? Double ?? general.pitch,
                        voiceVolume: defaults?.object(forKey: "\(prefix).voiceVolume") as? Double ?? 1.0
                    )
                    return (descriptor.identifier, RHVoicePerVoiceSettings(useCustomSettings: custom, settings: settings))
                }
            )
        )
    }

    private static func sharedDefaults() -> UserDefaults? {
        UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)
    }

    private static func snapshotFileURL() -> URL? {
        let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: RHVoiceSharedSettings.appGroupID)
        let url = containerURL?.appendingPathComponent(RHVoiceSharedSettings.snapshotFileName)
        #if DEBUG
        NSLog("SNAPSHOT URL: \(url?.path ?? "nil") (Group: \(RHVoiceSharedSettings.appGroupID))")
        #endif
        return url
    }
}

final class RHVoiceSharedSettingsSnapshotCache {
    typealias SnapshotLoader = () -> RHVoiceSharedSettingsSnapshot

    private let queue: DispatchQueue
    private let lock = NSLock()
    private let loader: SnapshotLoader
    private let notificationNames: [String]
    private var cachedSnapshot: RHVoiceSharedSettingsSnapshot
    private var observingDarwinNotifications = false

    init(
        queue: DispatchQueue = DispatchQueue(label: "com.rhvoice.UkrainianVoices.shared-settings-cache", qos: .utility),
        notificationNames: [String] = [
            RHVoiceSharedSettings.settingsChangedNotificationName,
            RHVoiceSharedSettings.personalDictionaryChangedNotificationName
        ],
        initialSnapshot: RHVoiceSharedSettingsSnapshot = .initial(),
        loader: @escaping SnapshotLoader = RHVoiceSharedSettingsStore.loadSnapshot
    ) {
        self.queue = queue
        self.notificationNames = notificationNames
        self.cachedSnapshot = initialSnapshot
        self.loader = loader
    }

    convenience init(
        queue: DispatchQueue = DispatchQueue(label: "com.rhvoice.UkrainianVoices.shared-settings-cache", qos: .utility),
        notificationName: String,
        initialSnapshot: RHVoiceSharedSettingsSnapshot = .initial(),
        loader: @escaping SnapshotLoader = RHVoiceSharedSettingsStore.loadSnapshot
    ) {
        self.init(
            queue: queue,
            notificationNames: [notificationName],
            initialSnapshot: initialSnapshot,
            loader: loader
        )
    }

    deinit {
        if observingDarwinNotifications {
            CFNotificationCenterRemoveObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                Unmanaged.passUnretained(self).toOpaque(),
                nil,
                nil
            )
        }
    }

    func start() {
        startObservingDarwinNotifications()
        refreshAsync(reason: "startup")
    }

    func snapshot() -> RHVoiceSharedSettingsSnapshot {
        lock.lock()
        let snapshot = cachedSnapshot
        lock.unlock()
        return snapshot
    }

    /// Returns the freshest snapshot it can read without blocking the caller for
    /// longer than `timeout`. On a healthy App Group the disk read finishes in well
    /// under a millisecond, so a changed accelerator/speed applies on the very next
    /// utterance — the behaviour builds up to 157 had. On a wedged container (the
    /// macOS 26 unauthorised-group hang) the read is abandoned after `timeout` and
    /// the last cached value is used, so the voice never freezes.
    func snapshotRefreshingNow(timeout: TimeInterval = 0.2) -> RHVoiceSharedSettingsSnapshot {
        let semaphore = DispatchSemaphore(value: 0)
        queue.async { [weak self] in
            guard let self else { semaphore.signal(); return }
            let snapshot = self.loader()
            self.lock.lock()
            self.cachedSnapshot = snapshot
            self.lock.unlock()
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + timeout)
        // Fresh value if the load finished in time; last-known value if it timed out.
        return snapshot()
    }

    func refreshAsync(reason: String) {
        queue.async { [weak self] in
            guard let self else { return }
            let snapshot = self.loader()
            self.lock.lock()
            self.cachedSnapshot = snapshot
            self.lock.unlock()
            #if DEBUG
            NSLog("RHVoiceSharedSettingsSnapshotCache refreshed reason=\(reason) revision=\(snapshot.revision)")
            #endif
        }
    }

    private func startObservingDarwinNotifications() {
        guard !observingDarwinNotifications else { return }
        observingDarwinNotifications = true
        for notificationName in notificationNames {
            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                Unmanaged.passUnretained(self).toOpaque(),
                Self.darwinNotificationCallback,
                notificationName as CFString,
                nil,
                .deliverImmediately
            )
        }
    }

    private static let darwinNotificationCallback: CFNotificationCallback = { _, observer, _, _, _ in
        guard let observer else { return }
        let cache = Unmanaged<RHVoiceSharedSettingsSnapshotCache>
            .fromOpaque(observer)
            .takeUnretainedValue()
        cache.refreshAsync(reason: "darwin")
    }
}

private extension JSONEncoder {
    static var rhvoiceEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var rhvoiceDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
