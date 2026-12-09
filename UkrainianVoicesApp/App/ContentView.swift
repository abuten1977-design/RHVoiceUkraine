//
//  ContentView.swift
//  Ukrainian Voices for VoiceOver
//

import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
#if os(iOS)
import RHVoiceBridge
#else
import RHVoiceKit
#endif
#if os(macOS)
import AppKit
#endif

private let appGroup = RHVoiceSharedSettings.appGroupID
private let defaults = UserDefaults(suiteName: appGroup) ?? .standard
private let enabledVoiceIdentifiersKey = RHVoiceSharedSettings.enabledVoiceIdentifiersKey
private let selectedVoiceIdentifierKey = RHVoiceSharedSettings.selectedVoiceIdentifierKey
private let defaultEnabledVoiceIdentifiers = RHVoiceSharedSettings.defaultEnabledVoiceIdentifiers
private let preferredLanguageOrder = ["Українська", "Англійська"]
private let donorDisclaimerText = NSLocalizedString("Застосунок RHVoice UA розробляється громадською організацією «Харківський центр реабілітації молодих осіб з інвалідністю та членів їх сімей «Право вибору» за підтримки Акселераційної програми Act to Drive Change проєкту «Фенікс: Сила спільнот», що виконується Фондом Східна Європа коштом Європейського Союзу. Наповнення застосунку є відповідальністю ГО «Харківський центр реабілітації молодих осіб з інвалідністю та членів їх сімей «Право вибору» та необов’язково відображає позицію Фонду Східна Європа та ЄС.", comment: "")
private let donorLogosAccessibilityLabel = NSLocalizedString("Логотипи донорів: Європейський Союз — Прямуємо разом, Фонд Східна Європа, Фенікс — Сила спільнот, Act to Drive Change.", comment: "")

private struct LicenseItem: Identifiable {
    let title: String
    let license: String
    let attribution: String
    let note: String
    let url: URL?

    var id: String { title }
}

private let sourceCodeURL = URL(string: "https://github.com/abuten1977-design/RHVoiceUkraine")!

private let licenseItems: [LicenseItem] = [
    .init(
        title: NSLocalizedString("RHVoice UA (цей застосунок)", comment: ""),
        license: NSLocalizedString("GPL-3.0 або пізніша, з дозволом для App Store", comment: ""),
        attribution: NSLocalizedString("ГО «Право вибору»", comment: ""),
        note: NSLocalizedString("Вихідний код відкритий. Ви маєте право отримати повний код саме цієї збірки, змінювати його і поширювати далі на умовах GPL-3.", comment: ""),
        url: sourceCodeURL
    ),
    .init(
        title: NSLocalizedString("Рушій RHVoice", comment: ""),
        license: NSLocalizedString("GPL-3.0 або пізніша (частина файлів — LGPL-2.1)", comment: ""),
        attribution: NSLocalizedString("Ольга Яковлева", comment: ""),
        note: NSLocalizedString("Основний рушій синтезу. Розповсюдження через App Store дозволене окремим дозволом авторки від 3 серпня 2026 року.", comment: ""),
        url: URL(string: "https://github.com/RHVoice/RHVoice")
    ),
    .init(
        title: "hts_engine API",
        license: "3-clause BSD",
        attribution: "HTS Working Group, Nagoya Institute of Technology, Tokyo Institute of Technology",
        note: NSLocalizedString("Copyright (c) 2001-2015 Nagoya Institute of Technology; 2001-2008 Tokyo Institute of Technology. All rights reserved. Файли у складі RHVoice змінені авторкою рушія.", comment: ""),
        url: URL(string: "http://hts-engine.sourceforge.net/")
    ),
    .init(
        title: "sonic",
        license: "Apache-2.0",
        attribution: "Bill Cox",
        note: NSLocalizedString("Зміна темпу мовлення без спотворення голосу.", comment: ""),
        url: URL(string: "https://www.apache.org/licenses/LICENSE-2.0")
    ),
    .init(
        title: "Boost, rapidxml, utf8cpp",
        license: "Boost Software License 1.0",
        attribution: "Boost contributors, Marcin Kalicinski, Nemanja Trifunovic",
        note: NSLocalizedString("Допоміжні бібліотеки у складі рушія.", comment: ""),
        url: URL(string: "https://www.boost.org/LICENSE_1_0.txt")
    ),
    .init(
        title: "ZIPFoundation",
        license: "MIT",
        attribution: "Thomas Zoechling",
        note: NSLocalizedString("Розпакування завантажених голосів.", comment: ""),
        url: URL(string: "https://github.com/weichsel/ZIPFoundation")
    ),
    .init(
        title: "Anatol",
        license: "LGPL-2.1",
        attribution: NSLocalizedString("Диктор Анатолій Подорожко; команда «Синтезатор української мови»: Artem Plaksin, Volodymyr Pyrih, Sergey Parshakov, Zvonimir Stanecic", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін.", comment: ""),
        url: URL(string: "https://facebook.com/syntezator")
    ),
    .init(
        title: "Natalia",
        license: "LGPL-2.1",
        attribution: NSLocalizedString("Дикторка Наталія Чехаль; команда «Синтезатор української мови»: Artem Plaksin, Volodymyr Pyrih, Tomasz Bilecki, Zvonimir Stanecic", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін.", comment: ""),
        url: URL(string: "https://facebook.com/syntezator")
    ),
    .init(
        title: "Marianna",
        license: "CC BY-ND 4.0",
        attribution: NSLocalizedString("Дикторка Marianna Firtka; команда «Синтезатор української мови»: Artem Plaksin, Volodymyr Pyrih, Maryna Herelyuk, Sergey Parshakov, Beka Gozalishvili", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін (ліцензія забороняє похідні).", comment: ""),
        url: URL(string: "https://creativecommons.org/licenses/by-nd/4.0/")
    ),
    .init(
        title: "Volodymyr",
        license: "CC BY-ND 4.0",
        attribution: NSLocalizedString("Диктор Володимир Беглов; команда «Синтезатор української мови»", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін (ліцензія забороняє похідні).", comment: ""),
        url: URL(string: "https://creativecommons.org/licenses/by-nd/4.0/")
    ),
    .init(
        title: "Iryna",
        license: "CC BY-NC-ND 4.0",
        attribution: NSLocalizedString("Дикторка Ірина Басараб; записи — ГО «Право вибору»; модель — команда «Синтезатор української мови»", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін; ліцензія забороняє похідні та комерційне використання.", comment: ""),
        url: URL(string: "https://creativecommons.org/licenses/by-nc-nd/4.0/")
    ),
    .init(
        title: "IrynaPro2",
        license: "CC BY-NC-ND 4.0",
        attribution: NSLocalizedString("Дикторка Ірина Басараб; записи — ГО «Право вибору»; модель — команда «Синтезатор української мови»", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін; ліцензія забороняє похідні та комерційне використання.", comment: ""),
        url: URL(string: "https://creativecommons.org/licenses/by-nc-nd/4.0/")
    ),
    .init(
        title: "IrynaNova16",
        license: "CC BY-NC-ND 4.0",
        attribution: NSLocalizedString("Дикторка Ірина Басараб; записи — ГО «Право вибору»; модель — ГО «Право вибору»", comment: ""),
        note: NSLocalizedString("Український голос. Дані розповсюджуються без змін; ліцензія забороняє похідні та комерційне використання.", comment: ""),
        url: URL(string: "https://creativecommons.org/licenses/by-nc-nd/4.0/")
    ),
    .init(
        title: NSLocalizedString("Англійські голоси: Ben, Clara, Sarah, Raj", comment: ""),
        license: "CMU / Festvox",
        attribution: NSLocalizedString("Carnegie Mellon University, корпус CMU ARCTIC", comment: ""),
        note: NSLocalizedString("Завантажуються за потреби. Моделі натреновано для рушія RHVoice, тобто це змінені похідні оригінальних даних.", comment: ""),
        url: URL(string: "http://www.festvox.org/cmu_arctic/")
    ),
    .init(
        title: NSLocalizedString("Англійські мовні дані (cmulex)", comment: ""),
        license: "CMU Pronouncing Dictionary",
        attribution: "Carnegie Mellon University",
        note: NSLocalizedString("Потрібні для читання латиниці українським голосом.", comment: ""),
        url: URL(string: "https://github.com/cmusphinx/cmudict")
    )
]

private let legalNoticeText = NSLocalizedString("""
RHVoice UA. Copyright © 2026 ГО «Харківський центр реабілітації молодих осіб з інвалідністю та членів їх сімей «Право вибору».

Ця програма розповсюджується за GNU General Public License версії 3 або, на ваш вибір, будь-якої пізнішої версії, разом із додатковим дозволом на розповсюдження через Apple App Store.

Програма постачається БЕЗ ЖОДНИХ ГАРАНТІЙ, у тому числі без гарантій придатності для продажу чи для конкретної мети.

Ви маєте право поширювати копії цієї програми та змінювати її на умовах GPL-3. Ви також маєте право отримати повний вихідний код саме цієї збірки.
""", comment: "")

private var buildIdentityText: String {
    let info = Bundle.main.infoDictionary ?? [:]
    let version = info["CFBundleShortVersionString"] as? String ?? "1.0"
    let build = info["CFBundleVersion"] as? String ?? "?"
    return String(format: NSLocalizedString("Версія %@, збірка %@. Вихідний код цієї збірки позначено тегом build-%@ у репозиторії проєкту.", comment: ""), version, build, build)
}

/// Повні тексти ліцензій, що постачаються ВСЕРЕДИНІ застосунку (вимога GPL-3 §4:
/// копія ліцензії має супроводжувати програму, а не лежати лише в репозиторії).
private struct LicenseTextsView: View {
    /// Тексти можуть лежати або текою `LICENSES/`, або файлами в корені бандла —
    /// залежно від того, як їх скопіювала збірка. Шукаємо обидва варіанти,
    /// щоб екран ніколи не був порожнім (баг збірки 212).
    private var files: [URL] {
        let fm = FileManager.default
        if let dir = Bundle.main.url(forResource: "LICENSES", withExtension: nil),
           let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            let texts = items.filter { $0.pathExtension.lowercased() == "txt" }
            if !texts.isEmpty { return texts.sorted { $0.lastPathComponent < $1.lastPathComponent } }
        }
        let names = ["GPL-3.0", "LGPL-2.1", "Apache-2.0-sonic", "BSL-1.0",
                     "MIT-ZIPFoundation", "BSD-3-Clause-hts_engine",
                     "CC-BY-ND-4.0", "CMU-Festvox", "CMU-cmudict"]
        return names.compactMap { Bundle.main.url(forResource: $0, withExtension: "txt") }
    }

    var body: some View {
        List {
            if files.isEmpty {
                Text("Тексти ліцензій не знайдено у цій збірці. Вони доступні у репозиторії проєкту, тека LICENSES.")
                    .foregroundColor(.secondary)
            } else {
                ForEach(files, id: \.self) { file in
                    NavigationLink {
                        LicenseTextDetailView(file: file)
                    } label: {
                        Text(file.deletingPathExtension().lastPathComponent)
                    }
                    .accessibilityLabel(String(format: NSLocalizedString("Ліцензія %@", comment: ""), file.deletingPathExtension().lastPathComponent))
                }
            }
        }
        .navigationTitle("Повні тексти")
    }
}

private struct LicenseTextDetailView: View {
    let file: URL

    var body: some View {
        ScrollView {
            Text((try? String(contentsOf: file, encoding: .utf8)) ?? NSLocalizedString("Не вдалося прочитати текст ліцензії.", comment: ""))
                .font(.footnote)
                .textSelection(.enabled)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(file.deletingPathExtension().lastPathComponent)
    }
}

private struct SpeechComponentDiagnosticReport: Equatable {
    let summary: String
    let details: [String]
}

private struct VoiceDefinition: Identifiable, Hashable {
    let name: String
    let identifier: String
    let language: String
    let profileName: String
    let sampleText: String

    var id: String { identifier }

    /// ВБУДОВАНІ УКРАЇНСЬКІ голоси показуються кирилицею: латинське ім'я
    /// український рушій читає з англійським акцентом (аудит доступності, збірка 206). Тому в системі вони лишаються Anatol/Marianna/…, а на екрані —
    /// Анатол/Маріанна/… Це свідоме розходження саме для них.
    /// ЗАВАНТАЖУВАНІ АНГЛІЙСЬКІ голоси — навпаки, латиницею в обох місцях
    /// (див. нижче). Двигун і система знають голос лише за
    /// profileName/identifier — їх не чіпаємо.
    var displayName: String {
        switch profileName {
        case "Anatol": return NSLocalizedString("Анатол", comment: "")
        case "Marianna": return NSLocalizedString("Маріанна", comment: "")
        case "Natalia": return NSLocalizedString("Наталія", comment: "")
        case "Volodymyr": return NSLocalizedString("Володимир", comment: "")
        case "Iryna": return NSLocalizedString("Ірина", comment: "")
        // Завантажені голоси приходять з ЛАТИНСЬКОЮ назвою («Ben», «Clara»…) —
        // свідоме рішення 14.09.2026: у роторі ім'я озвучує сам англійський
        // голос, а кирилиці він не читає, тож «Бен» звучало як тиша.
        default: return NSLocalizedString(name, comment: "")
        }
    }

    var languageTitle: String {
        switch language {
        case "uk-UA": return "Українська"
        case "en-US": return "Англійська"
        default: return language
        }
    }

    init(_ descriptor: RHVoiceVoiceDescriptor) {
        self.name = descriptor.name
        self.identifier = descriptor.identifier
        self.language = descriptor.language
        self.profileName = descriptor.profileName
        self.sampleText = descriptor.sampleText
    }
}

private struct VoiceSettingsState: Equatable {
    var useCustomSettings = true
    var rate = 0.5
    var volume = 1.0
    var speedMultiplier = 1.0
    var sentencePauseStrength: RHVoicePauseStrength = .none
    var wordGap = 0.0
    var pitch = 1.0
    var voiceVolume = 1.0

    func withSpeedMultiplier(_ value: Double) -> VoiceSettingsState {
        var copy = self
        copy.speedMultiplier = value
        return copy
    }

    func neutralizedVoiceOverControlledSettings() -> VoiceSettingsState {
        var copy = self
        copy.rate = 0.5
        copy.volume = 1.0
        copy.pitch = 1.0
        return copy
    }
}

private struct AcceleratorPreset: Identifiable, Hashable {
    let title: String
    let multiplier: Double

    var id: Double { multiplier }
}

private let acceleratorPresets: [AcceleratorPreset] = [
    .init(title: NSLocalizedString("Повільно", comment: ""), multiplier: 0.8),
    .init(title: NSLocalizedString("Нормально", comment: ""), multiplier: 1.0),
    .init(title: NSLocalizedString("Трохи швидше", comment: ""), multiplier: 1.15),
    .init(title: NSLocalizedString("Швидко", comment: ""), multiplier: 1.3),
    .init(title: NSLocalizedString("Дуже швидко", comment: ""), multiplier: 1.5)
]

// Каталог голосів живе в ContentViewModel.voiceCatalog: він динамічний —
// завантажені голоси (напр. англійські) з'являються поруч з українськими
// одразу після download, без перезапуску застосунку.

@MainActor
private final class PreviewPlaybackController {
    enum PreviewError: LocalizedError {
        case synthesisFailed(String)

        var errorDescription: String? {
            switch self {
            case .synthesisFailed(let voiceName):
                return String(format: NSLocalizedString("Не вдалося синтезувати зразок для голосу %@.", comment: ""), voiceName)
            }
        }
    }

    // Двигун створюється ЛІНИВО і ТІЛЬКИ на цій черзі: RHVoiceEngine init пише в
    // App-Group контейнер (RHVoiceConfig), що на macOS 26 може заблокуватись
    // назавжди — блокуватись має фоновий потік, а не вікно (раніше движок створювався в init моделі вікна і вішав застосунок, щойно
    // VoiceOver заходив у вікно).
    private let engineQueue = DispatchQueue(label: "com.rhvoice.UkrainianVoices.preview-engine", qos: .userInitiated)
    private var previewEngine: RHVoiceEngine?
    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var isPlayerAttached = false

    func play(
        text: String,
        voiceName: String,
        rate: Double,
        volume: Double,
        pitch: Double = 1.0,
        onFinish: @escaping @MainActor () -> Void,
        onError: @escaping @MainActor (Error) -> Void
    ) {
        let requestStart = CFAbsoluteTimeGetCurrent()
        engineQueue.async { [weak self] in
            guard let self else { return }
            if self.previewEngine == nil {
                self.previewEngine = RHVoiceEngine()
            }
            let synthStart = CFAbsoluteTimeGetCurrent()
            guard let engine = self.previewEngine,
                  let buffer = engine.synthesize(
                      text,
                      voice: voiceName,
                      rate: rate,
                      volume: volume,
                      pitch: pitch
                  ) else {
                DispatchQueue.main.async { onError(PreviewError.synthesisFailed(voiceName)) }
                return
            }
            let synthMs = Int(((CFAbsoluteTimeGetCurrent() - synthStart) * 1000).rounded())

            DispatchQueue.main.async {
                do {
                    #if os(iOS)
                    // Audio session must be active before local preview playback on iOS.
                    try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
                    try AVAudioSession.sharedInstance().setActive(true)
                    #endif

                    self.playerNode.stop()
                    self.audioEngine.stop()
                    self.audioEngine.reset()

                    if !self.isPlayerAttached {
                        self.audioEngine.attach(self.playerNode)
                        self.isPlayerAttached = true
                    }

                    self.audioEngine.connect(self.playerNode, to: self.audioEngine.mainMixerNode, format: buffer.format)
                    try self.audioEngine.start()

                    self.playerNode.scheduleBuffer(buffer, at: nil, options: .interrupts) {
                        DispatchQueue.main.async {
                            onFinish()
                        }
                    }
                    self.playerNode.play()
                    let totalMs = Int(((CFAbsoluteTimeGetCurrent() - requestStart) * 1000).rounded())
                    LogCollector.shared.log("Preview latency voice=\(voiceName) chars=\(text.count) synthMs=\(synthMs) totalToPlayMs=\(totalMs)")
                } catch {
                    onError(error)
                }
            }
        }
    }

    func stop() {
        playerNode.stop()
        audioEngine.stop()
        audioEngine.reset()
    }
}

@MainActor
private final class ContentViewModel: ObservableObject {
    @Published var voiceCatalog: [VoiceDefinition]
    @Published var rate: Double
    @Published var volume: Double
    @Published var speedMultiplier: Double
    @Published var pitch: Double
    @Published var sentencePauseStrength: RHVoicePauseStrength
    @Published var wordGap: Double
    @Published var testText: String
    @Published var enabledVoiceIdentifiers: Set<String>
    @Published var selectedVoiceIdentifier: String
    @Published var voiceSettingsByIdentifier: [String: VoiceSettingsState]
    @Published var editingVoice: VoiceDefinition?
    @Published var isPreviewPlaying = false
    @Published var statusMessage = ""
    @Published var isRunningSpeechComponentDiagnostics = false
    @Published var speechComponentDiagnosticReport: SpeechComponentDiagnosticReport?
    @Published var debugLogSize: Int = 0
    @Published var debugLogShareURL: URL?
    @Published var extendedDiagnosticsEnabled: Bool = false
    @Published var datesAsWordsEnabled: Bool = true
    @Published var timeAsWordsEnabled: Bool = true
    @Published var abbreviationsAsWordsEnabled: Bool = true
    @Published var slashFractionsAsWordsEnabled: Bool = true
    @Published var abbreviationDictionaryEnabled: Bool = true
    @Published var phoneNumberProcessingEnabled: Bool = true
    @Published var phoneNumberReadingMode: RHVoicePhoneNumberReadingMode = .groups
    @Published var personalDictionaryEntries: [PersonalDictionaryEntry]
    @Published var personalDictionaryStatus: PersonalDictionaryFileStatus
    @Published var abbreviationDictionaryEntries: [AbbreviationDictionaryEntry] = []
    @Published var abbreviationDictionaryShareURL: URL?
    @Published var sharedStorageState: SharedStorageState = .loading

    enum SharedStorageState: Equatable {
        case loading
        case ready
        case unavailable
    }

    // App-Group disk IO must never run on the main thread: on macOS 26 an
    // unauthorized group container makes mkdirat/open block forever, freezing
    // the whole window (new-Mac launch hang).
    private static let storageQueue = DispatchQueue(label: "com.rhvoice.UkrainianVoices.app-storage", qos: .userInitiated)

    private let playbackController = PreviewPlaybackController()

    init() {
        let general = RHVoiceSpeechSettings.recommended
        let initialCatalog = RHVoiceSharedSettings.builtInVoiceCatalog.map(VoiceDefinition.init)
        self.voiceCatalog = initialCatalog
        self.rate = 0.5
        self.volume = Self.clampBaselineMultiplier(general.volume)
        self.speedMultiplier = Self.clampSpeedMultiplier(general.speedMultiplier)
        self.pitch = general.pitch
        self.sentencePauseStrength = general.sentencePauseStrength
        self.wordGap = Self.clampWordGap(general.wordGap)
        self.testText = "Привіт! Це тест українського голосу."
        self.enabledVoiceIdentifiers = Self.normalizedEnabledVoices([])
        self.selectedVoiceIdentifier = RHVoiceSharedSettings.defaultVoiceIdentifier
        self.personalDictionaryEntries = []
        self.personalDictionaryStatus = PersonalDictionaryFileStatus(
            dictionaryPath: nil,
            metadataPath: nil,
            dictionaryExists: false,
            metadataExists: false,
            dictionarySize: 0,
            metadataSize: 0,
            dictionaryModifiedAt: nil,
            metadataModifiedAt: nil
        )
        self.voiceSettingsByIdentifier = Dictionary(uniqueKeysWithValues: initialCatalog.map { voice in
            (voice.identifier, VoiceSettingsState(
                useCustomSettings: true,
                rate: 0.5,
                volume: 1.0,
                speedMultiplier: Self.clampSpeedMultiplier(general.speedMultiplier),
                sentencePauseStrength: general.sentencePauseStrength,
                wordGap: Self.clampWordGap(general.wordGap),
                pitch: 1.0
            ))
        })

        bootstrapFromDisk()
        refreshVoiceCatalog()
        NotificationCenter.default.addObserver(
            forName: RHVoiceDownloadableVoices.inProcessListChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshVoiceCatalog()
        }
    }

    /// Перечитує каталог (вбудовані + завантажені) у фоні: диск App Group не можна
    /// чіпати на main (на macOS 26 це вішало вікно). Нові завантажені голоси одразу вмикаються.
    func refreshVoiceCatalog() {
        Self.storageQueue.async { [weak self] in
            let downloaded = RHVoiceDownloadableVoices.scanInstalledVoices()
            let catalog = (RHVoiceSharedSettings.builtInVoiceCatalog + downloaded).map(VoiceDefinition.init)
            DispatchQueue.main.async {
                self?.applyRefreshedCatalog(catalog)
            }
        }
    }

    private func applyRefreshedCatalog(_ catalog: [VoiceDefinition]) {
        let previousIds = Set(voiceCatalog.map(\.identifier))
        let newIds = Set(catalog.map(\.identifier))
        guard previousIds != newIds else { return }
        voiceCatalog = catalog

        var stateChanged = false
        for voice in catalog where !previousIds.contains(voice.identifier) {
            // Щойно завантажений голос одразу доступний, як і вбудовані.
            if !enabledVoiceIdentifiers.contains(voice.identifier) {
                enabledVoiceIdentifiers.insert(voice.identifier)
                stateChanged = true
            }
            if voiceSettingsByIdentifier[voice.identifier] == nil {
                voiceSettingsByIdentifier[voice.identifier] = Self.loadStoredSettings(
                    for: voice.identifier,
                    fallbackRate: rate,
                    fallbackVolume: volume,
                    fallbackSpeedMultiplier: speedMultiplier,
                    fallbackSentencePauseStrength: sentencePauseStrength,
                    fallbackWordGap: wordGap,
                    fallbackPitch: pitch
                )
            }
        }
        let removedEnabled = enabledVoiceIdentifiers.filter { !newIds.contains($0) }
        if !removedEnabled.isEmpty {
            enabledVoiceIdentifiers.subtract(removedEnabled)
            stateChanged = true
        }
        normalizeSelection()
        if stateChanged, sharedStorageState == .ready {
            persistVoiceState()
            AVSpeechSynthesisProviderVoice.updateSpeechVoices()
        }
    }

    private func bootstrapFromDisk() {
        Self.storageQueue.async { [weak self] in
            RHVoiceMacAppGroupMigration.migrateIfNeeded { message in
                LogCollector.shared.log(message)
            }
            // ⭐28.09.2026: папку налаштувань рушія готує ЗАСТОСУНОК на старті —
            // розширенню запис заборонена (замір 26.08). Після міграції
            // контейнера, бо джерело словника лежить у ньому.
            if let outcome = RHVoiceEngineConfigPreparation.prepareForApp() {
                LogCollector.shared.log("Папка налаштувань рушія: conf=\(outcome.engineConfigCopied), словник наголосів=\(outcome.personalDictionaryCopied)")
            } else {
                LogCollector.shared.log("Папку налаштувань рушія приготувати НЕ вдалося")
            }
            let snapshot = RHVoiceSharedSettingsStore.loadSnapshot()
            let entries = PersonalUserDictionary.loadEntries()
            let abbreviationEntries = (try? AbbreviationDictionary.loadEntries().get()) ?? []
            let status = PersonalUserDictionary.fileStatus()
            let logSize = DebugLogShareHelper.logSize()
            let shareURL = DebugLogShareHelper.logExists() ? DebugLogShareHelper.logURL : nil
            DispatchQueue.main.async {
                self?.applyLoadedState(snapshot: snapshot, entries: entries, abbreviationEntries: abbreviationEntries, status: status, logSize: logSize, shareURL: shareURL)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, self.sharedStorageState == .loading else { return }
            self.sharedStorageState = .unavailable
            self.setStatus(NSLocalizedString("Спільне сховище недоступне: налаштування і словник тимчасово не зберігаються. Голоси працюють.", comment: ""))
        }
    }

    private func applyLoadedState(
        snapshot: RHVoiceSharedSettingsSnapshot,
        entries: [PersonalDictionaryEntry],
        abbreviationEntries: [AbbreviationDictionaryEntry],
        status: PersonalDictionaryFileStatus,
        logSize: Int,
        shareURL: URL?
    ) {
        let storedEnabled = Set(snapshot.enabledVoiceIdentifiers)
        let initialRate = snapshot.generalSettings.rate
        let initialVolume = Self.clampBaselineMultiplier(snapshot.generalSettings.volume)
        let initialSpeedMultiplier = Self.clampSpeedMultiplier(snapshot.generalSettings.speedMultiplier)
        let initialSentencePauseStrength = snapshot.generalSettings.sentencePauseStrength
        let initialWordGap = Self.clampWordGap(snapshot.generalSettings.wordGap)

        enabledVoiceIdentifiers = Self.normalizedEnabledVoices(storedEnabled)
        selectedVoiceIdentifier = snapshot.selectedVoiceIdentifier
        volume = initialVolume
        speedMultiplier = initialSpeedMultiplier
        sentencePauseStrength = initialSentencePauseStrength
        wordGap = initialWordGap
        pitch = snapshot.generalSettings.pitch
        personalDictionaryEntries = entries
        abbreviationDictionaryEntries = abbreviationEntries
        personalDictionaryStatus = status
        debugLogSize = logSize
        debugLogShareURL = shareURL
        voiceSettingsByIdentifier = Dictionary(uniqueKeysWithValues: voiceCatalog.map { voice in
            if let stored = snapshot.perVoiceSettings[voice.identifier] {
                return (voice.identifier, VoiceSettingsState(
                    useCustomSettings: true,
                    rate: stored.settings.rate,
                    volume: 1.0,
                    speedMultiplier: Self.clampSpeedMultiplier(stored.settings.speedMultiplier),
                    sentencePauseStrength: stored.settings.sentencePauseStrength,
                    wordGap: Self.clampWordGap(stored.settings.wordGap),
                    pitch: 1.0,
                    voiceVolume: Self.clampVoiceVolume(stored.settings.voiceVolume)
                ).neutralizedVoiceOverControlledSettings())
            }
            return (voice.identifier, ContentViewModel.loadStoredSettings(for: voice.identifier, fallbackRate: initialRate, fallbackVolume: initialVolume, fallbackSpeedMultiplier: initialSpeedMultiplier, fallbackSentencePauseStrength: initialSentencePauseStrength, fallbackWordGap: initialWordGap, fallbackPitch: snapshot.generalSettings.pitch))
        })

        normalizeSelection()
        sharedStorageState = .ready
        persistGeneralSettings()
        persistVoiceState()
    }

    var groupedVoices: [(String, [VoiceDefinition])] {
        Dictionary(grouping: voiceCatalog, by: { $0.languageTitle })
            .sorted { lhs, rhs in
                (preferredLanguageOrder.firstIndex(of: lhs.key) ?? preferredLanguageOrder.count) <
                (preferredLanguageOrder.firstIndex(of: rhs.key) ?? preferredLanguageOrder.count)
            }
    }

    var enabledVoices: [VoiceDefinition] {
        voiceCatalog.filter { enabledVoiceIdentifiers.contains($0.identifier) }
    }

    var selectedVoice: VoiceDefinition? {
        voiceCatalog.first(where: { $0.identifier == selectedVoiceIdentifier })
    }

    func enabledCount(for voices: [VoiceDefinition]) -> Int {
        voices.filter { enabledVoiceIdentifiers.contains($0.identifier) }.count
    }

    func isEnabled(_ voice: VoiceDefinition) -> Bool {
        enabledVoiceIdentifiers.contains(voice.identifier)
    }

    func settings(for voice: VoiceDefinition) -> VoiceSettingsState {
        voiceSettingsByIdentifier[voice.identifier] ??
            Self.loadStoredSettings(
                for: voice.identifier,
                fallbackRate: rate,
                fallbackVolume: volume,
                fallbackSpeedMultiplier: speedMultiplier,
                fallbackSentencePauseStrength: sentencePauseStrength,
                fallbackWordGap: wordGap,
                fallbackPitch: pitch
            )
    }

    func setVoiceEnabled(_ voice: VoiceDefinition, enabled: Bool) {
        if enabled {
            enabledVoiceIdentifiers.insert(voice.identifier)
            if enabledVoiceIdentifiers.count == 1 {
                selectedVoiceIdentifier = voice.identifier
            }
        } else {
            enabledVoiceIdentifiers.remove(voice.identifier)
            if selectedVoiceIdentifier == voice.identifier {
                selectedVoiceIdentifier = enabledVoices.first?.identifier ?? RHVoiceSharedSettings.defaultVoiceIdentifier
            }
        }
        persistVoiceState()
        AVSpeechSynthesisProviderVoice.updateSpeechVoices()
        setStatus(String(format: NSLocalizedString("Зробити голос %@ доступним: %@.", comment: ""), NSLocalizedString(voice.displayName, comment: ""), enabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: "")))
    }

    func selectVoiceForPreview(_ voice: VoiceDefinition) {
        if !isEnabled(voice) {
            enabledVoiceIdentifiers.insert(voice.identifier)
        }
        selectedVoiceIdentifier = voice.identifier
        persistVoiceState()
        setStatus(String(format: NSLocalizedString("Голос %@ вибрано для прослуховування.", comment: ""), voice.displayName))
    }

    func listenToSample(for voice: VoiceDefinition) {
        selectedVoiceIdentifier = voice.identifier
        persistVoiceState()
        previewVoice(voice, overrideText: voice.sampleText)
    }

    func previewSelectedVoice() {
        guard let voice = selectedVoice else {
            setStatus(NSLocalizedString("Спочатку виберіть голос.", comment: ""))
            return
        }
        previewVoice(voice, overrideText: testText)
    }

    func previewDictionaryText(_ text: String) {
        guard let voice = selectedVoice ?? voiceCatalog.first else {
            setStatus(NSLocalizedString("Спочатку виберіть голос.", comment: ""))
            return
        }
        previewVoice(voice, overrideText: text)
    }

    func reloadPersonalDictionary() {
        guard sharedStorageState == .ready else { return }
        Self.storageQueue.async { [weak self] in
            let entries = PersonalUserDictionary.loadEntries()
            let status = PersonalUserDictionary.fileStatus()
            DispatchQueue.main.async {
                self?.personalDictionaryEntries = entries
                self?.personalDictionaryStatus = status
            }
        }
    }

    func reloadAbbreviationDictionary() {
        guard sharedStorageState == .ready else { return }
        Self.storageQueue.async { [weak self] in
            let entries = (try? AbbreviationDictionary.loadEntries().get()) ?? []
            DispatchQueue.main.async { self?.abbreviationDictionaryEntries = entries }
        }
    }

    func prepareAbbreviationDictionaryExport() {
        guard sharedStorageState == .ready else { return }
        Self.storageQueue.async { [weak self] in
            do {
                let entries = try AbbreviationDictionary.loadEntries().get()
                let url = try AbbreviationDictionary.makeExportFile(entries: entries)
                DispatchQueue.main.async { self?.abbreviationDictionaryShareURL = url }
            } catch {
                DispatchQueue.main.async { self?.setStatus(String(format: NSLocalizedString("Не вдалося підготувати файл словника: %@", comment: ""), error.localizedDescription)) }
            }
        }
    }

    func importAbbreviationDictionary(_ preview: AbbreviationDictionaryImportPreview, mode: AbbreviationDictionaryImportMode) {
        guard sharedStorageState == .ready else {
            setStatus(AbbreviationDictionaryError.appGroupUnavailable.localizedDescription)
            return
        }
        Self.storageQueue.async { [weak self] in
            do {
                let existing = try AbbreviationDictionary.loadEntries().get()
                let result = AbbreviationDictionary.applyImport(preview, to: existing, mode: mode)
                try AbbreviationDictionary.save(entries: result.entries)
                DispatchQueue.main.async {
                    self?.abbreviationDictionaryEntries = result.entries
                    self?.prepareAbbreviationDictionaryExport()
                    self?.setStatus(result.summary.spokenDescription)
                }
            } catch {
                DispatchQueue.main.async { self?.setStatus(String(format: NSLocalizedString("Не вдалося завантажити словник: %@", comment: ""), error.localizedDescription)) }
            }
        }
    }

    func reportAbbreviationDictionaryMessage(_ message: String) {
        setStatus(message)
    }

    func saveAbbreviationDictionaryEntry(oldAbbreviation: String?, abbreviation: String, replacement: String) -> Bool {
        guard sharedStorageState == .ready else {
            setStatus(AbbreviationDictionaryError.appGroupUnavailable.localizedDescription)
            return false
        }
        do {
            if let oldAbbreviation {
                try AbbreviationDictionary.updateEntry(oldAbbreviation: oldAbbreviation, abbreviation: abbreviation, replacement: replacement)
                setStatus(NSLocalizedString("Запис словника замін оновлено.", comment: ""))
            } else {
                try AbbreviationDictionary.addEntry(abbreviation: abbreviation, replacement: replacement)
                setStatus(NSLocalizedString("Запис додано до словника замін.", comment: ""))
            }
            reloadAbbreviationDictionary()
            prepareAbbreviationDictionaryExport()
            return true
        } catch {
            setStatus(error.localizedDescription)
            return false
        }
    }

    func removeAbbreviationDictionaryEntry(_ entry: AbbreviationDictionaryEntry) {
        guard sharedStorageState == .ready else {
            setStatus(AbbreviationDictionaryError.appGroupUnavailable.localizedDescription)
            return
        }
        do {
            try AbbreviationDictionary.removeEntry(abbreviation: entry.abbreviation)
            reloadAbbreviationDictionary()
            prepareAbbreviationDictionaryExport()
            setStatus(String(format: NSLocalizedString("Запис «%@» видалено зі словника замін.", comment: ""), entry.abbreviation))
        } catch {
            setStatus(error.localizedDescription)
        }
    }

    func savePersonalDictionaryEntry(id: UUID?, displayWord: String, stressedWord: String) -> Bool {
        guard sharedStorageState == .ready else {
            setStatus(PersonalUserDictionaryError.appGroupUnavailable.localizedDescription)
            return false
        }
        do {
            if let id {
                try PersonalUserDictionary.updateEntry(id: id, displayWord: displayWord, stressedWord: stressedWord)
                setStatus(NSLocalizedString("Запис словника оновлено.", comment: ""))
            } else {
                try PersonalUserDictionary.addEntry(displayWord: displayWord, stressedWord: stressedWord)
                setStatus(NSLocalizedString("Запис додано до словника.", comment: ""))
            }
            reloadPersonalDictionary()
            return true
        } catch {
            setStatus(error.localizedDescription)
            return false
        }
    }

    func removePersonalDictionaryEntry(_ entry: PersonalDictionaryEntry) {
        guard sharedStorageState == .ready else {
            setStatus(PersonalUserDictionaryError.appGroupUnavailable.localizedDescription)
            return
        }
        do {
            try PersonalUserDictionary.removeEntry(id: entry.id)
            reloadPersonalDictionary()
            setStatus(String(format: NSLocalizedString("Запис «%@» видалено зі словника.", comment: ""), entry.displayWord))
        } catch {
            setStatus(error.localizedDescription)
        }
    }

    func stopPreview() {
        playbackController.stop()
        isPreviewPlaying = false
        setStatus(NSLocalizedString("Прослуховування зупинено.", comment: ""))
    }

    func applyVoicesToSystem() {
        persistVoiceState()
        AVSpeechSynthesisProviderVoice.updateSpeechVoices()
        let message = enabledVoiceIdentifiers.isEmpty
            ? NSLocalizedString("Зараз немає доступних голосів RHVoice.", comment: "")
            : String(format: NSLocalizedString("Список системних голосів оновлено. Доступних голосів: %@.", comment: ""), String(enabledVoiceIdentifiers.count))
        setStatus(message)
    }

    func resetToRecommendedVoices() {
        enabledVoiceIdentifiers = defaultEnabledVoiceIdentifiers
        selectedVoiceIdentifier = RHVoiceSharedSettings.defaultVoiceIdentifier
        persistVoiceState()
        AVSpeechSynthesisProviderVoice.updateSpeechVoices()
        setStatus(NSLocalizedString("Рекомендовані голоси відновлено: усі українські голоси.", comment: ""))
    }

    func runSpeechComponentDiagnostics() {
#if os(macOS)
        isRunningSpeechComponentDiagnostics = true
        speechComponentDiagnosticReport = nil
        setStatus(NSLocalizedString("Запущено діагностику мовного компонента.", comment: ""))

        Task { @MainActor [weak self] in
            guard let self else { return }

            let flags = AudioComponentFlags([.sandboxSafe, .isV3AudioUnit]).rawValue
            let description = AudioComponentDescription(
                componentType: kAudioUnitType_SpeechSynthesizer,
                componentSubType: fourCharCode("rhvc"),
                componentManufacturer: fourCharCode("RHVo"),
                componentFlags: flags,
                componentFlagsMask: flags
            )

            let manager = AVAudioUnitComponentManager.shared()
            let components = manager.components(matching: description)
            var details = [String]()
            details.append("Query type=ausp subtype=rhvc manufacturer=RHVo")
            details.append("Matching components: \(components.count)")

            if components.isEmpty {
                details.append("No speech synthesizer components matched the expected AudioComponentDescription.")
                finishSpeechComponentDiagnostics(
                    summary: "System did not return any RHVoice speech components.",
                    details: details
                )
                return
            }

            for component in components {
                let desc = component.audioComponentDescription
                details.append("Component: \(component.name)")
                details.append("  type=\(fourCharString(desc.componentType)) subtype=\(fourCharString(desc.componentSubType)) manufacturer=\(fourCharString(desc.componentManufacturer))")
                details.append("  flags=\(desc.componentFlags) mask=\(desc.componentFlagsMask)")

                do {
                    _ = try await AVAudioUnit.instantiate(
                        with: desc,
                        options: [.loadOutOfProcess]
                    )
                    details.append("  instantiate=OK")
                    finishSpeechComponentDiagnostics(
                        summary: "System found and instantiated the RHVoice speech component.",
                        details: details
                    )
                    return
                } catch {
                    let nsError = error as NSError
                    details.append("  instantiate=FAIL domain=\(nsError.domain) code=\(nsError.code) message=\(nsError.localizedDescription)")
                }
            }

            finishSpeechComponentDiagnostics(
                summary: "System found the RHVoice speech component, but instantiation failed.",
                details: details
            )
        }
#else
        setStatus(NSLocalizedString("Діагностика мовного компонента доступна лише на macOS.", comment: ""))
#endif
    }

    func refreshDebugLogState() {
        Self.storageQueue.async { [weak self] in
            let size = DebugLogShareHelper.logSize()
            let shareURL = DebugLogShareHelper.logExists() ? DebugLogShareHelper.logURL : nil
            let extendedEnabled = UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?
                .bool(forKey: RHVoiceSharedSettings.extendedDiagnosticsKey) ?? false
            let defaults = UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)
            let datesAsWords = defaults?.object(forKey: RHVoiceSharedSettings.datesAsWordsKey) == nil
                ? true
                : (defaults?.bool(forKey: RHVoiceSharedSettings.datesAsWordsKey) ?? true)
            DispatchQueue.main.async {
                self?.debugLogSize = size
                self?.debugLogShareURL = shareURL
                self?.extendedDiagnosticsEnabled = extendedEnabled
                self?.datesAsWordsEnabled = datesAsWords
                self?.timeAsWordsEnabled = defaults?.object(forKey: RHVoiceSharedSettings.timeAsWordsKey) == nil
                    ? true : (defaults?.bool(forKey: RHVoiceSharedSettings.timeAsWordsKey) ?? true)
                self?.abbreviationsAsWordsEnabled = defaults?.object(forKey: RHVoiceSharedSettings.abbreviationsAsWordsKey) == nil
                    ? true : (defaults?.bool(forKey: RHVoiceSharedSettings.abbreviationsAsWordsKey) ?? true)
                self?.slashFractionsAsWordsEnabled = defaults?.object(forKey: RHVoiceSharedSettings.slashFractionsAsWordsKey) == nil
                    ? true : (defaults?.bool(forKey: RHVoiceSharedSettings.slashFractionsAsWordsKey) ?? true)
                self?.abbreviationDictionaryEnabled = defaults?.object(forKey: RHVoiceSharedSettings.abbreviationDictionaryEnabledKey) == nil
                    ? true : (defaults?.bool(forKey: RHVoiceSharedSettings.abbreviationDictionaryEnabledKey) ?? true)
                self?.phoneNumberProcessingEnabled = defaults?.object(forKey: RHVoiceSharedSettings.phoneNumberProcessingKey) == nil
                    ? true : (defaults?.bool(forKey: RHVoiceSharedSettings.phoneNumberProcessingKey) ?? true)
                self?.phoneNumberReadingMode = defaults?.string(forKey: RHVoiceSharedSettings.phoneNumberReadingModeKey)
                    .flatMap(RHVoicePhoneNumberReadingMode.init(rawValue:)) ?? .groups
            }
        }
    }

    func setDatesAsWords(_ enabled: Bool) {
        datesAsWordsEnabled = enabled
        announceToggleState(NSLocalizedString("Читати дати словами", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?
                .set(enabled, forKey: RHVoiceSharedSettings.datesAsWordsKey)
        }
    }

    func setTimeAsWords(_ enabled: Bool) {
        timeAsWordsEnabled = enabled
        announceToggleState(NSLocalizedString("Читати час словами", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?.set(enabled, forKey: RHVoiceSharedSettings.timeAsWordsKey)
        }
    }

    func setSlashFractionsAsWords(_ enabled: Bool) {
        slashFractionsAsWordsEnabled = enabled
        announceToggleState(NSLocalizedString("Читати дроби словами", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?.set(enabled, forKey: RHVoiceSharedSettings.slashFractionsAsWordsKey)
        }
    }

    func setAbbreviationsAsWords(_ enabled: Bool) {
        abbreviationsAsWordsEnabled = enabled
        announceToggleState(NSLocalizedString("Розгортати скорочення", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?.set(enabled, forKey: RHVoiceSharedSettings.abbreviationsAsWordsKey)
        }
    }

    func setAbbreviationDictionaryEnabled(_ enabled: Bool) {
        abbreviationDictionaryEnabled = enabled
        announceToggleState(NSLocalizedString("Застосовувати словник замін", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?.set(enabled, forKey: RHVoiceSharedSettings.abbreviationDictionaryEnabledKey)
        }
    }

    func setPhoneNumberProcessing(_ enabled: Bool) {
        phoneNumberProcessingEnabled = enabled
        announceToggleState(NSLocalizedString("Обробляти телефонні номери", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?.set(enabled, forKey: RHVoiceSharedSettings.phoneNumberProcessingKey)
        }
    }

    func setPhoneNumberReadingMode(_ mode: RHVoicePhoneNumberReadingMode) {
        phoneNumberReadingMode = mode
        Self.storageQueue.async { [weak self] in
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?.set(mode.rawValue, forKey: RHVoiceSharedSettings.phoneNumberReadingModeKey)
            DispatchQueue.main.async {
                self?.setStatus(mode == .groups ? NSLocalizedString("Номери читаються групами.", comment: "") : NSLocalizedString("Номери читаються по цифрах.", comment: ""))
            }
        }
    }

    func setExtendedDiagnostics(_ enabled: Bool) {
        extendedDiagnosticsEnabled = enabled
        announceToggleState(NSLocalizedString("Розширена діагностика", comment: ""), enabled: enabled)
        Self.storageQueue.async {
            UserDefaults(suiteName: RHVoiceSharedSettings.appGroupID)?
                .set(enabled, forKey: RHVoiceSharedSettings.extendedDiagnosticsKey)
        }
    }

    func clearDebugLog() {
        Self.storageQueue.async { [weak self] in
            DebugLogShareHelper.clearLog()
            let size = DebugLogShareHelper.logSize()
            let shareURL = DebugLogShareHelper.logExists() ? DebugLogShareHelper.logURL : nil
            DispatchQueue.main.async {
                self?.debugLogSize = size
                self?.debugLogShareURL = shareURL
                self?.setStatus(NSLocalizedString("Лог очищено.", comment: ""))
            }
        }
    }

    func updateGeneralRate(_ value: Double) {
        rate = value
        persistGeneralSettings()
    }

    func updateGeneralVolume(_ value: Double) {
        volume = value
        persistGeneralSettings()
    }

    func updateGeneralSpeedMultiplier(_ value: Double) {
        speedMultiplier = Self.clampSpeedMultiplier(value)
        persistGeneralSettings()
    }

    func updateGeneralSentencePauseStrength(_ value: RHVoicePauseStrength) {
        sentencePauseStrength = value
        persistGeneralSettings()
    }

    func updateGeneralWordGap(_ value: Double) {
        wordGap = Self.clampWordGap(value)
        persistGeneralSettings()
    }

    func updateSettings(_ settings: VoiceSettingsState, for identifier: String) {
        var normalizedSettings = settings
            .withSpeedMultiplier(Self.clampSpeedMultiplier(settings.speedMultiplier))
            .neutralizedVoiceOverControlledSettings()
        normalizedSettings.useCustomSettings = true
        normalizedSettings.volume = 1.0
        normalizedSettings.pitch = 1.0
        normalizedSettings.voiceVolume = Self.clampVoiceVolume(settings.voiceVolume)
        voiceSettingsByIdentifier[identifier] = normalizedSettings
        let prefix = voiceSettingsKeyPrefix(for: identifier)
        defaults.set(true, forKey: "\(prefix).useCustomSettings")
        defaults.set(normalizedSettings.rate, forKey: "\(prefix).rate")
        defaults.set(normalizedSettings.volume, forKey: "\(prefix).volume")
        defaults.set(normalizedSettings.speedMultiplier, forKey: "\(prefix).speedMultiplier")
        defaults.set(normalizedSettings.sentencePauseStrength.rawValue, forKey: "\(prefix).sentencePauseStrength")
        // Rollback safety only, written immediately for the same reason as in
        // `persistGeneralSettings()` (build 226): `persistSharedSnapshot()`
        // below may not run this session if `sharedStorageState` never reaches `.ready`.
        defaults.set(normalizedSettings.sentencePauseStrength.legacyMilliseconds, forKey: "\(prefix).sentencePause")
        defaults.set(Self.clampWordGap(normalizedSettings.wordGap), forKey: "\(prefix).wordGap")
        defaults.set(normalizedSettings.pitch, forKey: "\(prefix).pitch")
        defaults.set(normalizedSettings.voiceVolume, forKey: "\(prefix).voiceVolume")
        persistSharedSnapshot()
    }

    private func previewVoice(_ voice: VoiceDefinition, overrideText: String? = nil) {
        let text = (overrideText?.isEmpty == false) ? overrideText! : voice.sampleText
        let currentSettings = settings(for: voice)
        let voiceName = voice.profileName

        LogCollector.shared.log("Preview request voice=\(voice.name) profile=\(voiceName) textLength=\(text.count)")

        isPreviewPlaying = true
        setStatus(String(format: NSLocalizedString("Готую голос %@…", comment: ""), voice.displayName))
        playbackController.play(
            text: text,
            voiceName: voiceName,
            rate: currentSettings.speedMultiplier,
            volume: Self.clampVoiceVolume(currentSettings.voiceVolume),
            pitch: 1.0,
            onFinish: { [weak self] in
                guard let self else { return }
                self.isPreviewPlaying = false
                self.setStatus(NSLocalizedString("Прослуховування завершено.", comment: ""))
            },
            onError: { [weak self] error in
                guard let self else { return }
                self.isPreviewPlaying = false
                self.setStatus(error.localizedDescription)
            }
        )
    }

    private func persistVoiceState() {
        defaults.set(Array(enabledVoiceIdentifiers).sorted(), forKey: enabledVoiceIdentifiersKey)
        defaults.set(selectedVoiceIdentifier, forKey: selectedVoiceIdentifierKey)
        persistSharedSnapshot()
    }

    private func persistGeneralSettings() {
        defaults.set(0.5, forKey: RHVoiceSharedSettings.rateKey)
        defaults.set(1.0, forKey: RHVoiceSharedSettings.volumeKey)
        defaults.set(Self.clampSpeedMultiplier(speedMultiplier), forKey: RHVoiceSharedSettings.speedMultiplierKey)
        defaults.set(sentencePauseStrength.rawValue, forKey: RHVoiceSharedSettings.sentencePauseStrengthKey)
        // Rollback safety only (see `RHVoicePauseStrength.legacyMilliseconds`),
        // written immediately: `persistSharedSnapshot()` below writes the same
        // legacy key too, but only after a background disk round-trip guarded
        // by `sharedStorageState == .ready`, which can simply never run. Without
        // this line a user who rolls back to build ≤225 while that guard is
        // blocking would read a stale legacy value (build 226).
        defaults.set(sentencePauseStrength.legacyMilliseconds, forKey: RHVoiceSharedSettings.sentencePauseKey)
        defaults.set(Self.clampWordGap(wordGap), forKey: RHVoiceSharedSettings.wordGapKey)
        defaults.set(1.0, forKey: RHVoiceSharedSettings.pitchKey)
        persistSharedSnapshot()
    }

    private func normalizeSelection() {
        if !enabledVoiceIdentifiers.contains(selectedVoiceIdentifier) {
            selectedVoiceIdentifier = enabledVoices.first?.identifier ?? RHVoiceSharedSettings.defaultVoiceIdentifier
        }
    }

    private func setStatus(_ message: String) {
        statusMessage = message
        LogCollector.shared.log(message)
        announce(message)
    }

    /// Toggle values must be spoken while VoiceOver still has focus on that
    /// toggle. Persisting to the App Group happens independently and must not
    /// delay this user feedback.
    private func announceToggleState(_ title: String, enabled: Bool) {
        let message = String(format: NSLocalizedString("%@: %@.", comment: ""), title, enabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
        statusMessage = message
        LogCollector.shared.log(message)
        DispatchQueue.main.async { announce(message) }
    }

    private func finishSpeechComponentDiagnostics(summary: String, details: [String]) {
        isRunningSpeechComponentDiagnostics = false
        speechComponentDiagnosticReport = SpeechComponentDiagnosticReport(summary: summary, details: details)
        details.forEach { LogCollector.shared.log("Speech diagnostics: \($0)") }
        setStatus(summary)
    }

    private func persistSharedSnapshot() {
        // Не писати, поки фонове завантаження не підтвердило доступність сховища:
        // на несправному контейнері запис висне, а до .ready писати ще й нічого.
        guard sharedStorageState == .ready else { return }
        let settings = RHVoiceSpeechSettings(
            rate: 0.5,
            volume: 1.0,
            speedMultiplier: Self.clampSpeedMultiplier(speedMultiplier),
            sentencePauseStrength: sentencePauseStrength,
            wordGap: Self.clampWordGap(wordGap),
            pitch: 1.0
        )
        let perVoice = Dictionary(uniqueKeysWithValues: voiceCatalog.map { voice -> (String, RHVoicePerVoiceSettings) in
            let state = voiceSettingsByIdentifier[voice.identifier] ?? VoiceSettingsState(
                useCustomSettings: true,
                rate: 0.5,
                volume: 1.0,
                speedMultiplier: settings.speedMultiplier,
                sentencePauseStrength: settings.sentencePauseStrength,
                wordGap: settings.wordGap,
                pitch: 1.0
            )
            return (
                voice.identifier,
                RHVoicePerVoiceSettings(
                    useCustomSettings: true,
                    settings: RHVoiceSpeechSettings(
                        rate: 0.5,
                        volume: 1.0,
                        speedMultiplier: Self.clampSpeedMultiplier(state.speedMultiplier),
                        sentencePauseStrength: state.sentencePauseStrength,
                        wordGap: Self.clampWordGap(state.wordGap),
                        pitch: 1.0,
                        voiceVolume: Self.clampVoiceVolume(state.voiceVolume)
                    )
                )
            )
        })
        let enabledSorted = Array(enabledVoiceIdentifiers).sorted()
        let selected = selectedVoiceIdentifier

        // Дискова частина (читання revision + запис) — у фоновій черзі: див. коментар
        // біля storageQueue. Значення зібрані на main вище.
        Self.storageQueue.async { [weak self] in
            let previousRevision = RHVoiceSharedSettingsStore.loadSnapshot().revision
            let snapshot = RHVoiceSharedSettingsSnapshot(
                schemaVersion: 1,
                revision: previousRevision + 1,
                updatedAt: Date(),
                voiceCatalog: RHVoiceSharedSettings.voiceCatalog,
                enabledVoiceIdentifiers: enabledSorted,
                selectedVoiceIdentifier: selected,
                generalSettings: settings,
                perVoiceSettings: perVoice
            )
            do {
                try RHVoiceSharedSettingsStore.saveSnapshot(snapshot)
            } catch {
                DispatchQueue.main.async {
                    self?.setStatus(String(format: NSLocalizedString("Не вдалося зберегти спільні налаштування: %@", comment: ""), error.localizedDescription))
                }
            }
        }
    }

    private static func loadStoredSettings(
        for identifier: String,
        fallbackRate: Double,
        fallbackVolume: Double,
        fallbackSpeedMultiplier: Double,
        fallbackSentencePauseStrength: RHVoicePauseStrength,
        fallbackWordGap: Double,
        fallbackPitch: Double
    ) -> VoiceSettingsState {
        let prefix = voiceSettingsKeyPrefix(for: identifier)
        return VoiceSettingsState(
            useCustomSettings: true,
            rate: 0.5,
            volume: 1.0,
            speedMultiplier: Self.clampSpeedMultiplier(defaults.object(forKey: "\(prefix).speedMultiplier") as? Double ?? fallbackSpeedMultiplier),
            sentencePauseStrength: RHVoicePauseStrength.resolved(
                from: defaults,
                key: "\(prefix).sentencePauseStrength",
                legacyMillisecondsKey: "\(prefix).sentencePause",
                fallback: fallbackSentencePauseStrength
            ),
            wordGap: Self.clampWordGap(defaults.object(forKey: "\(prefix).wordGap") as? Double ?? fallbackWordGap),
            pitch: 1.0,
            voiceVolume: Self.clampVoiceVolume(defaults.object(forKey: "\(prefix).voiceVolume") as? Double ?? 1.0)
        )
    }

    private static func clampSpeedMultiplier(_ value: Double) -> Double {
        min(max(value, 0.8), 1.6)
    }

    private static func normalizedEnabledVoices(_ storedEnabled: Set<String>) -> Set<String> {
        let defaultOnly: Set<String> = [RHVoiceSharedSettings.defaultVoiceIdentifier]
        if storedEnabled.isEmpty || storedEnabled == defaultOnly {
            return defaultEnabledVoiceIdentifiers
        }
        return storedEnabled
    }

    private static func clampBaselineMultiplier(_ value: Double) -> Double {
        min(max(value, 0.5), 2.0)
    }

    /// Range of the per-voice loudness slider; the engine caps volume at 2.0
    /// (`params.cpp` MAX_VOLUME) and adds its limiter above 1.0.
    static let voiceVolumeRange: ClosedRange<Double> = 0.5...2.0

    fileprivate static func clampVoiceVolume(_ value: Double) -> Double {
        min(max(value, voiceVolumeRange.lowerBound), voiceVolumeRange.upperBound)
    }

    private static func clampWordGap(_ value: Double) -> Double {
        min(max(value, 0.0), 300.0)
    }

    private static func clampPitch(_ value: Double) -> Double {
        min(max(value, 0.5), 2.0)
    }
}

private func fourCharCode(_ string: String) -> OSType {
    string.utf8.reduce(0) { ($0 << 8) + OSType($1) }
}

private func fourCharString(_ code: OSType) -> String {
    let bytes: [UInt8] = [
        UInt8((code >> 24) & 0xFF),
        UInt8((code >> 16) & 0xFF),
        UInt8((code >> 8) & 0xFF),
        UInt8(code & 0xFF)
    ]
    return String(bytes: bytes, encoding: .macOSRoman) ?? "\(code)"
}

struct ContentView: View {
    @StateObject private var model = ContentViewModel()
    @StateObject private var voiceDownloadManager = VoiceDownloadManager()

    private var voiceCatalog: [VoiceDefinition] { model.voiceCatalog }

    var body: some View {
        #if os(macOS)
        macBody
        #else
        iosBody
        #endif
    }

    private var iosBody: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(voiceCatalog) { voice in
                        NavigationLink {
                            settingsScreen(for: voice)
                        } label: {
                            voiceRow(voice)
                        }
                        .accessibilityLabel("\(NSLocalizedString(voice.displayName, comment: "")), \(NSLocalizedString(voice.languageTitle, comment: ""))")
                        .accessibilityValue(model.isEnabled(voice) ? NSLocalizedString("Доступний", comment: "") : NSLocalizedString("Вимкнений", comment: ""))
                        .accessibilityHint("Відкрити налаштування голосу")
                    }
                }

                Section {
                    personalDictionaryLink
                    abbreviationDictionaryLink
                    downloadableLanguagesLink
                }

                readingSection

                Section("Довідка") {
                    howToLink
                    aboutLink
                    licensesLink
                }

                if model.sharedStorageState == .unavailable {
                    Section {
                        Text("Спільне сховище недоступне — зміни налаштувань і словника не зберігаються.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .accessibilityLabel("Увага: спільне сховище недоступне, зміни не зберігаються")
                    }
                }

                if !model.statusMessage.isEmpty {
                    Section {
                        Text(model.statusMessage)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .accessibilityLabel(String(format: NSLocalizedString("Стан: %@", comment: ""), model.statusMessage))
                    }
                }

                // Роздiл дiагностики ПРИБРАНО з iнтерфейсу (08.09.2026).
                // Причина: забрати журнал користувач не може нi за яких налаштувань —
                // розширенню заборонена будь-яка запис (доведено 26.08.2026), а системний
                // журнал знiмається лише комп'ютером по кабелю. Перемикач, який нiчого не
                // дає людинi, — смiття в iнтерфейсi i зайве питання на перевiрцi Apple.
                // Запис у СИСТЕМНИЙ журнал (NUMBER_DIAG) лишається пiд прапорцем
                // RHVOICE_DIAG — це прилад для замiрiв по кабелю, а не екран.
            }
            .navigationTitle("Українські голоси")
            .onAppear {
                model.refreshDebugLogState()
            }
        }
#if os(macOS)
        .frame(minWidth: 520, minHeight: 520)
        .onAppear {
            model.refreshDebugLogState()
            DispatchQueue.main.async {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            }
        }
#endif
    }

    #if os(macOS)
    private var macBody: some View {
        NavigationStack {
            ScrollView {
                if model.sharedStorageState == .unavailable {
                    Text("Спільне сховище недоступне — зміни налаштувань і словника не зберігаються.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .accessibilityLabel("Увага: спільне сховище недоступне, зміни не зберігаються")
                }

                VStack(spacing: 0) {
                    ForEach(voiceCatalog) { voice in
                        NavigationLink {
                            settingsScreen(for: voice)
                        } label: {
                            voiceRow(voice)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 10)
                                .padding(.horizontal, 12)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(NSLocalizedString(voice.displayName, comment: "")), \(NSLocalizedString(voice.languageTitle, comment: ""))")
                        .accessibilityValue(model.isEnabled(voice) ? NSLocalizedString("Доступний", comment: "") : NSLocalizedString("Вимкнений", comment: ""))
                        .accessibilityHint("Відкрити налаштування голосу")

                        if voice.id != voiceCatalog.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.vertical, 8)

                Divider()

                personalDictionaryLink
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                Divider()

                abbreviationDictionaryLink
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                Divider()

                downloadableLanguagesLink
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                Divider()

                VStack(spacing: 0) {
                    howToLink
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)

                    Divider()

                    macGuideLink
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)

                    Divider()

                    aboutLink
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)

                    Divider()

                    licensesLink
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                }

                Divider()

                readingSection
                    .padding(.horizontal, 12)

                // Роздiл дiагностики ПРИБРАНО з iнтерфейсу (08.09.2026).
                // Причина: забрати журнал користувач не може нi за яких налаштувань —
                // розширенню заборонена будь-яка запис (доведено 26.08.2026), а системний
                // журнал знiмається лише комп'ютером по кабелю. Перемикач, який нiчого не
                // дає людинi, — смiття в iнтерфейсi i зайве питання на перевiрцi Apple.
                // Запис у СИСТЕМНИЙ журнал (NUMBER_DIAG) лишається пiд прапорцем
                // RHVOICE_DIAG — це прилад для замiрiв по кабелю, а не екран.
            }
            .navigationTitle("Українські голоси")
        }
        .frame(minWidth: 520, minHeight: 520)
        .onAppear {
            DispatchQueue.main.async {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            }
        }
    }
    #endif

    private func settingsScreen(for voice: VoiceDefinition) -> some View {
        VoiceSettingsScreen(
            voice: voice,
            settings: Binding(
                get: { model.settings(for: voice) },
                set: { model.updateSettings($0, for: voice.identifier) }
            ),
            isEnabled: Binding(
                get: { model.isEnabled(voice) },
                set: { model.setVoiceEnabled(voice, enabled: $0) }
            ),
            isPreviewPlaying: model.isPreviewPlaying,
            playSample: { model.listenToSample(for: voice) },
            stopPreview: { model.stopPreview() }
        )
    }

    private func voiceRow(_ voice: VoiceDefinition) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(NSLocalizedString(voice.displayName, comment: ""))
                .font(.headline)
            Text(NSLocalizedString(voice.languageTitle, comment: ""))
                .font(.caption)
                .foregroundColor(.secondary)
            Text(model.isEnabled(voice) ? NSLocalizedString("Доступний", comment: "") : NSLocalizedString("Вимкнений", comment: ""))
                .font(.caption)
                .foregroundColor(model.isEnabled(voice) ? .secondary : .orange)
        }
    }

    @ViewBuilder
    private var readingSection: some View {
        Section("Читання") {
            Toggle(isOn: Binding(
                get: { model.datesAsWordsEnabled },
                set: { model.setDatesAsWords($0) }
            )) {
                Label("Читати дати словами", systemImage: "calendar")
            }
            .accessibilityValue(model.datesAsWordsEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Увімкнено: повні дати, як-от 10.07.2026, читаються словами — «десяте липня дві тисячі двадцять шостого року». Вимкнено: дати читаються цифрами.")

            Text("Стосується повних дат із чотиризначним роком. Короткі дати (10.07.26) завжди читаються цифрами.")
                .font(.footnote)
                .foregroundColor(.secondary)

            Toggle(isOn: Binding(get: { model.timeAsWordsEnabled }, set: { model.setTimeAsWords($0) })) {
                Label("Читати час словами", systemImage: "clock")
            }
            .accessibilityValue(model.timeAsWordsEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Увімкнено: 17:01 читається як час словами. Вимкнено: RHVoice не розгортає запис часу у години та хвилини.")

            Toggle(isOn: Binding(get: { model.abbreviationsAsWordsEnabled }, set: { model.setAbbreviationsAsWords($0) })) {
                Label("Розгортати скорочення", systemImage: "textformat.abc")
            }
            .accessibilityValue(model.abbreviationsAsWordsEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Увімкнено: 5 хв, 2 год, 30 сек, 3 кг і 10 км читаються повними словами. Вимкнено: скорочення лишаються без розгортання.")

            Toggle(isOn: Binding(get: { model.slashFractionsAsWordsEnabled }, set: { model.setSlashFractionsAsWords($0) })) {
                Label("Читати дроби словами", systemImage: "divide")
            }
            .accessibilityValue(model.slashFractionsAsWordsEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Увімкнено: 1/2 читається як «одна друга», 3/4 — «три четвертих». Вимкнено: коса риска читається словом «дріб».")

            Text("Стосується лише запису з однією косою рискою. Запис із нулем попереду, як 03/11, і з двома косими рисками, як 12/3/4, правило не чіпає.")
                .font(.footnote)
                .foregroundColor(.secondary)

            Toggle(isOn: Binding(get: { model.phoneNumberProcessingEnabled }, set: { model.setPhoneNumberProcessing($0) })) {
                Label("Обробляти телефонні номери", systemImage: "phone")
            }
            .accessibilityValue(model.phoneNumberProcessingEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Увімкнено: RHVoice розпізнає номери та читає їх обраним способом. Вимкнено: номер читає система без обробки RHVoice.")

            Picker("Читати номер", selection: Binding(get: { model.phoneNumberReadingMode }, set: { model.setPhoneNumberReadingMode($0) })) {
                Text("групами").tag(RHVoicePhoneNumberReadingMode.groups)
                Text("по цифрах").tag(RHVoicePhoneNumberReadingMode.digits)
            }
            .pickerStyle(.segmented)
            .disabled(!model.phoneNumberProcessingEnabled)
            .accessibilityHint("Групами: кожна частина номера читається як число. По цифрах: стара поведінка для запису номера на слух.")

        }
    }

    // НЕ ПIДКЛЮЧЕНО до жодного екрана з 08.09.2026: роздiл дiагностики прибрано з
    // iнтерфейсу (див. коментар у body). Код лишено на мiсцi навмисно — щоб
    // повернути роздiл у замiрочнiй збiрцi, достатньо знову викликати його з body.
    @ViewBuilder
    private var diagnosticSection: some View {
        Section("Діагностика") {
            Toggle(isOn: Binding(
                get: { model.extendedDiagnosticsEnabled },
                set: { model.setExtendedDiagnostics($0) }
            )) {
                Label("Розширена діагностика", systemImage: "stethoscope")
            }
            .accessibilityValue(model.extendedDiagnosticsEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Коли увімкнено, застосунок записує діагностику у файл. Діагностика синтезатора на iPhone доступна через кабель у системному журналі: iOS не дозволяє speech-extension записувати спільний файл.")

            Text("Цей файл містить діагностику застосунку. На iPhone журнал синтезатора VoiceOver доступний лише по кабелю в системному журналі: iOS забороняє extension записувати його у спільний файл.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .accessibilityLabel("Підказка щодо діагностики")

            NavigationLink {
                CapturedRequestsView()
            } label: {
                Label("Що почув синтезатор", systemImage: "text.magnifyingglass")
            }
            .accessibilityLabel("Що почув синтезатор")
            .accessibilityHint("Показує текст, який система віддала голосу. Потрібно для розбору скарг на читання чисел, часу і номерів.")

            Button {
                model.clearDebugLog()
            } label: {
                Label("Очистити лог", systemImage: "trash")
            }
            .accessibilityLabel("Очистити лог")
                .accessibilityHint("Стирає журнал застосунку. Не впливає на журнал синтезатора VoiceOver.")

            // Кеш із моделі, а не прямий виклик до контейнера: тіло view виконується
            // на main під час обходу VoiceOver, а containerURL/stat на macOS 26
            // може заблокуватись.
            if let url = model.debugLogShareURL {
                ShareLink(item: url) {
                    Label("Поділитись журналом застосунку", systemImage: "square.and.arrow.up")
                }
                .accessibilityLabel("Поділитись журналом застосунку")
                .accessibilityHint("Відкриває системне меню для надсилання діагностики застосунку. Журнал VoiceOver доступний по кабелю.")
            } else {
                Text("Журнал застосунку ще порожній.")
                    .foregroundColor(.secondary)
            }

            Text(String(format: NSLocalizedString("Розмір логу: %@ байт", comment: ""), String(model.debugLogSize)))
                .font(.footnote)
                .foregroundColor(.secondary)
                .accessibilityLabel(String(format: NSLocalizedString("Розмір логу: %@ байт", comment: ""), String(model.debugLogSize)))
        }
    }

    private var personalDictionaryLink: some View {
        NavigationLink {
            PersonalDictionaryView(
                entries: model.personalDictionaryEntries,
                fileStatus: model.personalDictionaryStatus,
                isPreviewPlaying: model.isPreviewPlaying,
                reload: { model.reloadPersonalDictionary() },
                save: { id, displayWord, stressedWord in
                    model.savePersonalDictionaryEntry(
                        id: id,
                        displayWord: displayWord,
                        stressedWord: stressedWord
                    )
                },
                delete: { entry in model.removePersonalDictionaryEntry(entry) },
                preview: { text in model.previewDictionaryText(text) },
                stopPreview: { model.stopPreview() }
            )
        } label: {
            Label("Мій словник", systemImage: "book.closed")
        }
        .accessibilityLabel("Мій словник")
        .accessibilityHint("Відкрити особистий словник вимови.")
    }

    private var abbreviationDictionaryLink: some View {
        NavigationLink {
            AbbreviationDictionaryView(
                entries: model.abbreviationDictionaryEntries,
                enabled: Binding(get: { model.abbreviationDictionaryEnabled }, set: { model.setAbbreviationDictionaryEnabled($0) }),
                reload: { model.reloadAbbreviationDictionary() },
                prepareExport: { model.prepareAbbreviationDictionaryExport() },
                shareURL: model.abbreviationDictionaryShareURL,
                save: { old, abbreviation, replacement in
                    model.saveAbbreviationDictionaryEntry(oldAbbreviation: old, abbreviation: abbreviation, replacement: replacement)
                },
                delete: { model.removeAbbreviationDictionaryEntry($0) },
                importDictionary: { preview, mode in model.importAbbreviationDictionary(preview, mode: mode) },
                reportMessage: { model.reportAbbreviationDictionaryMessage($0) }
            )
        } label: {
            Label("Словник замін", systemImage: "text.book.closed")
        }
        .accessibilityLabel("Словник замін")
        .accessibilityHint("Тут можна задати, як читати будь-яке слово: скорочення, абревіатуру, ім'я чи назву.")
    }

    private var downloadableLanguagesLink: some View {
        NavigationLink {
            DownloadableLanguagesView(downloadManager: voiceDownloadManager)
        } label: {
            Label("Мови", systemImage: "globe")
        }
        .accessibilityLabel("Мови")
        .accessibilityHint("Українська вбудована; голоси інших мов можна завантажити.")
    }

    private var howToLink: some View {
        NavigationLink {
            VoiceOverHowToView()
        } label: {
            Label("Як увімкнути голос", systemImage: "checklist")
        }
        .accessibilityLabel("Як увімкнути голос")
        .accessibilityHint("Відкрити інструкцію для увімкнення українського голосу у VoiceOver.")
    }

    #if os(macOS)
    private var macGuideLink: some View {
        NavigationLink {
            MacGuideView()
        } label: {
            Label("Довідка", systemImage: "book")
        }
        .accessibilityLabel("Довідка")
        .accessibilityHint("Відкрити коротку інструкцію для Mac.")
    }
    #endif

    private var aboutLink: some View {
        NavigationLink {
            AboutAcknowledgementView()
        } label: {
            Label("Про застосунок", systemImage: "info.circle")
        }
        .accessibilityLabel("Про застосунок")
        .accessibilityHint("Відкрити інформацію про застосунок і підтримку проєкту.")
    }

    private var licensesLink: some View {
        NavigationLink {
            LicensesView()
        } label: {
            Label("Ліцензії", systemImage: "doc.text")
        }
        .accessibilityLabel("Ліцензії")
        .accessibilityHint("Відкрити ліцензії і атрибуцію RHVoice та голосів.")
    }
}

private struct PersonalDictionaryView: View {
    let entries: [PersonalDictionaryEntry]
    let fileStatus: PersonalDictionaryFileStatus
    let isPreviewPlaying: Bool
    let reload: () -> Void
    let save: (UUID?, String, String) -> Bool
    let delete: (PersonalDictionaryEntry) -> Void
    let preview: (String) -> Void
    let stopPreview: () -> Void

    @State private var editingEntry: PersonalDictionaryEntry?
    @State private var isAddingEntry = false
    @State private var showsTechnicalInfo = false
    @State private var entryPendingDeletion: PersonalDictionaryEntry?

    var body: some View {
        dictionaryContent
            .navigationTitle("Мій словник")
#if !os(macOS)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    addButton
                }
            }
#endif
            .sheet(isPresented: $isAddingEntry) {
                PersonalDictionaryEditorView(
                    entry: nil,
                    isPreviewPlaying: isPreviewPlaying,
                    save: save,
                    preview: preview,
                    stopPreview: stopPreview
                )
            }
            .sheet(item: $editingEntry) { entry in
                PersonalDictionaryEditorView(
                    entry: entry,
                    isPreviewPlaying: isPreviewPlaying,
                    save: save,
                    preview: preview,
                    stopPreview: stopPreview
                )
            }
            .onAppear(perform: reload)
            // ⭐05.10.2026: було `confirmationDialog` (аркуш знизу). Замір:
            // VoiceOver бачить ЛИШЕ кнопку «Видалити», «Скасувати» недосяжна, хоча
            // жест «зиґзаґ» вікно закриває. В `alert` обидві кнопки лежать в одному
            // контейнері, тому VoiceOver проходить по них підряд.
            .alert(
                entryPendingDeletion.map { String(format: NSLocalizedString("Видалити запис «%@»?", comment: ""), $0.displayWord) } ?? NSLocalizedString("Видалити запис?", comment: ""),
                isPresented: Binding(
                    get: { entryPendingDeletion != nil },
                    set: { if !$0 { entryPendingDeletion = nil } }
                )
            ) {
                if let entry = entryPendingDeletion {
                    Button("Видалити", role: .destructive) {
                        delete(entry)
                        entryPendingDeletion = nil
                    }
                }
                Button("Скасувати", role: .cancel) {
                    entryPendingDeletion = nil
                }
            }
#if os(macOS)
            .frame(minWidth: 460, minHeight: 520)
#endif
    }

    private var addButton: some View {
        Button {
            isAddingEntry = true
        } label: {
            Label("Додати", systemImage: "plus")
        }
        .accessibilityLabel("Додати запис")
        .accessibilityHint("Відкриває форму нового слова.")
    }

    @ViewBuilder
    private var dictionaryContent: some View {
#if os(macOS)
        macContent
#else
        List {
            Section {
                technicalInfoRows
            }

            if entries.isEmpty {
                Section {
                    Text("Словник порожній.")
                        .foregroundColor(.secondary)
                        .accessibilityLabel("Особистий словник порожній")
                }
            } else {
                Section("Записи") {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            Button {
                                editingEntry = entry
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(entry.displayWord)
                                        .font(.headline)
                                    Text(entry.stressedWord)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(String(format: NSLocalizedString("%@, вимова %@", comment: ""), entry.displayWord, entry.stressedWord))
                            .accessibilityHint("Відкрити редагування запису. Доступна дія: Видалити.")
                            .accessibilityAction(named: "Видалити") {
                                entryPendingDeletion = entry
                            }

                            HStack {
                                entryActionButtons(entry)
                            }
                            .font(.caption)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                entryPendingDeletion = entry
                            } label: {
                                Label("Видалити", systemImage: "trash")
                            }
                            .accessibilityLabel(String(format: NSLocalizedString("Видалити %@", comment: ""), entry.displayWord))
                        }
                    }
                    .onDelete { offsets in
                        entryPendingDeletion = offsets.map { entries[$0] }.first
                    }
                }
            }
        }
#endif
    }

#if os(macOS)
    /// Mac: стопка замість List. Замір 09.10.2026 курсором VoiceOver: List на Маці
    /// звучить як «таблиця», у яку треба окремо входити, а кнопка «Додати» з панелі
    /// вікна зсередини таблиці недосяжна. Тут кожна дія — окрема звичайна кнопка.
    private var macContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                addButton
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                Divider()

                technicalInfoRows
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                Divider()

                if entries.isEmpty {
                    Text("Словник порожній.")
                        .foregroundColor(.secondary)
                        .accessibilityLabel("Особистий словник порожній")
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                } else {
                    Text("Записи")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, 12)
                        .padding(.top, 12)
                        .padding(.bottom, 6)

                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.displayWord)
                                    .font(.headline)
                                Text(entry.stressedWord)
                                    .foregroundColor(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(String(format: NSLocalizedString("%@, вимова %@", comment: ""), entry.displayWord, entry.stressedWord))

                            HStack(spacing: 12) {
                                Button("Редагувати запис") {
                                    editingEntry = entry
                                }
                                entryActionButtons(entry)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)

                        if entry.id != entries.last?.id {
                            Divider()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
#endif

    @ViewBuilder
    private var technicalInfoRows: some View {
        Button {
            showsTechnicalInfo.toggle()
            announce(String(format: NSLocalizedString("Технічна інформація: %@.", comment: ""), showsTechnicalInfo ? NSLocalizedString("Розгорнуто", comment: "") : NSLocalizedString("Згорнуто", comment: "")))
        } label: {
            HStack {
                Text("Технічна інформація")
                Spacer()
                Image(systemName: showsTechnicalInfo ? "chevron.up" : "chevron.down")
                    .foregroundColor(.secondary)
            }
        }
        .accessibilityLabel("Технічна інформація")
        .accessibilityValue(showsTechnicalInfo ? NSLocalizedString("Розгорнуто", comment: "") : NSLocalizedString("Згорнуто", comment: ""))
        .accessibilityHint("Розгортає або згортає стан файлів особистого словника.")

        if showsTechnicalInfo {
            VStack(alignment: .leading, spacing: 4) {
                Text(fileStatus.dictionaryExists ? String(format: NSLocalizedString("user_dictionary.txt: %@ байт", comment: ""), String(fileStatus.dictionarySize)) : NSLocalizedString("user_dictionary.txt: не створено", comment: ""))
                Text(fileStatus.metadataExists ? String(format: NSLocalizedString("user_dictionary_meta.json: %@ байт", comment: ""), String(fileStatus.metadataSize)) : NSLocalizedString("user_dictionary_meta.json: не створено", comment: ""))
                    .foregroundColor(.secondary)
                if let modifiedAt = fileStatus.dictionaryModifiedAt {
                    Text(String(format: NSLocalizedString("Оновлено: %@", comment: ""), modifiedAt.formatted(date: .numeric, time: .standard)))
                        .foregroundColor(.secondary)
                }
#if os(macOS)
                if let path = fileStatus.dictionaryPath {
                    Text(path)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                }
#endif
            }
            .font(.footnote)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func entryActionButtons(_ entry: PersonalDictionaryEntry) -> some View {
        Button {
            preview(entry.displayWord)
        } label: {
            Label("Перевірити слово", systemImage: "speaker.wave.2")
        }
        .disabled(entry.displayWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .accessibilityAddTraits(.startsMediaSession)
        .accessibilityHint("Промовляє звичайне слово, щоб перевірити застосування словника.")

        Button {
            preview(entry.stressedWord)
        } label: {
            Label("Вимова", systemImage: "waveform")
        }
        .disabled(entry.stressedWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .accessibilityAddTraits(.startsMediaSession)
        .accessibilityHint("Промовляє введений варіант вимови напряму.")

        Button(role: .destructive) {
            entryPendingDeletion = entry
        } label: {
            Label("Видалити", systemImage: "trash")
        }
        .accessibilityLabel(String(format: NSLocalizedString("Видалити %@", comment: ""), entry.displayWord))
        .accessibilityHint("Відкриває підтвердження перед видаленням запису.")
    }
}

private struct AbbreviationDictionaryView: View {
    let entries: [AbbreviationDictionaryEntry]
    @Binding var enabled: Bool
    let reload: () -> Void
    let prepareExport: () -> Void
    let shareURL: URL?
    let save: (String?, String, String) -> Bool
    let delete: (AbbreviationDictionaryEntry) -> Void
    let importDictionary: (AbbreviationDictionaryImportPreview, AbbreviationDictionaryImportMode) -> Void
    let reportMessage: (String) -> Void

    @State private var editingEntry: AbbreviationDictionaryEntry?
    @State private var isAddingEntry = false
    @State private var pendingDeletion: AbbreviationDictionaryEntry?
    @State private var isImporting = false
    @State private var pendingImport: AbbreviationDictionaryImportPreview?

    var body: some View {
        dictionaryContent
            .navigationTitle("Словник замін")
            .sheet(isPresented: $isAddingEntry) {
                AbbreviationDictionaryEditorView(entry: nil, save: save)
            }
            .sheet(item: $editingEntry) { entry in
                AbbreviationDictionaryEditorView(entry: entry, save: save)
            }
            .onAppear {
                reload()
                prepareExport()
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.plainText], allowsMultipleSelection: false) { result in
                guard case let .success(urls) = result, let url = urls.first else {
                    if case let .failure(error) = result { reportMessage(String(format: NSLocalizedString("Не вдалося відкрити файл словника: %@", comment: ""), error.localizedDescription)) }
                    return
                }
                readImportFile(url)
            }
            // ⭐01.10.2026: у цього діалогу не був заданий `titleVisibility` — питання
            // не озвучувалось. ⭐05.10.2026: правка пішла мимо, справжня причина
            // (замір) — «Скасувати» недосяжна для VoiceOver в аркуші знизу.
            // Тому тип вікна змінено на `alert`: обидві кнопки в одному контейнері.
            .alert(
                pendingDeletion.map { String(format: NSLocalizedString("Видалити запис «%@»?", comment: ""), $0.abbreviation) } ?? NSLocalizedString("Видалити запис?", comment: ""),
                isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })
            ) {
                if let entry = pendingDeletion {
                    Button("Видалити", role: .destructive) { delete(entry); pendingDeletion = nil }
                }
                Button("Скасувати", role: .cancel) { pendingDeletion = nil }
            }
            .confirmationDialog(
                "Як завантажити словник?",
                isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
                titleVisibility: .visible
            ) {
                Button("Додати до наявних") {
                    if let preview = pendingImport { importDictionary(preview, .add) }
                    pendingImport = nil
                }
                Button("Замінити мої записи", role: .destructive) {
                    if let preview = pendingImport { importDictionary(preview, .replace) }
                    pendingImport = nil
                }
                Button("Скасувати", role: .cancel) { pendingImport = nil }
            } message: {
                if let preview = pendingImport {
                    Text(String(format: NSLocalizedString("Знайдено записів: %@. Некоректних рядків буде пропущено: %@.", comment: ""), String(preview.entries.count), String(preview.skippedLines)))
                }
            }
    }

    @ViewBuilder
    private var dictionaryContent: some View {
#if os(macOS)
        macContent
#else
        List {
            Section {
                enabledToggle
            }

            Section("Власні записи") {
                Text("Тут можна задати, як читати будь-яке слово: скорочення, абревіатуру, ім'я чи назву.")
                    .font(.footnote)
                    .foregroundColor(.secondary)

                addButton

                if entries.isEmpty {
                    Text("Власних записів ще немає.")
                        .foregroundColor(.secondary)
                        .accessibilityLabel("Власний словник замін порожній")
                } else {
                    ForEach(entries) { entry in
                        Button {
                            editingEntry = entry
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.abbreviation).font(.headline)
                                Text(entry.replacement).foregroundColor(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(format: NSLocalizedString("%@, читати як %@", comment: ""), entry.abbreviation, entry.replacement))
                        .accessibilityHint("Відкрити редагування запису. Доступна дія: Видалити.")
                        .accessibilityAction(named: "Видалити") {
                            pendingDeletion = entry
                        }
                        .swipeActions {
                            Button(role: .destructive) { pendingDeletion = entry } label: {
                                Label("Видалити", systemImage: "trash")
                            }
                        }
                    }
                    .onDelete { offsets in pendingDeletion = offsets.map { entries[$0] }.first }
                }
            }

            Section("Базові заміни") {
                Text("Торкніться правила, щоб створити власне перевизначення. Власний запис із таким самим словом має пріоритет.")
                    .font(.footnote).foregroundColor(.secondary)
                ForEach(AbbreviationDictionary.bundledEntries) { entry in
                    bundledEntryButton(entry)
                }
            }

            Section("Обмін") {
                exchangeRows
            }

        }
#endif
    }

#if os(macOS)
    /// Mac: стопка замість List. Замір 09.10.2026 курсором VoiceOver: у List на Маці
    /// у власних записів не було жодної кнопки «Видалити» — лише свайп і приховану
    /// дію, а сам список звучав як «таблиця», у яку треба окремо входити.
    private var macContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                enabledToggle
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                Divider()

                macHeader("Власні записи")

                Text("Тут можна задати, як читати будь-яке слово: скорочення, абревіатуру, ім'я чи назву.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)

                addButton
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                if entries.isEmpty {
                    Text("Власних записів ще немає.")
                        .foregroundColor(.secondary)
                        .accessibilityLabel("Власний словник замін порожній")
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                } else {
                    ForEach(entries) { entry in
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.abbreviation).font(.headline)
                                Text(entry.replacement).foregroundColor(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(String(format: NSLocalizedString("%@, читати як %@", comment: ""), entry.abbreviation, entry.replacement))

                            HStack(spacing: 12) {
                                Button("Редагувати запис") {
                                    editingEntry = entry
                                }
                                Button(role: .destructive) {
                                    pendingDeletion = entry
                                } label: {
                                    Label("Видалити", systemImage: "trash")
                                }
                                .accessibilityLabel(String(format: NSLocalizedString("Видалити %@", comment: ""), entry.abbreviation))
                                .accessibilityHint("Відкриває підтвердження перед видаленням запису.")
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                    }
                }

                Divider()

                macHeader("Обмін")

                VStack(alignment: .leading, spacing: 10) {
                    exchangeRows
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

                Divider()

                macHeader("Базові заміни")

                Text("Натисніть правило, щоб створити власне перевизначення. Власний запис із таким самим словом має пріоритет.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)

                ForEach(AbbreviationDictionary.bundledEntries) { entry in
                    bundledEntryButton(entry)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func macHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 6)
    }
#endif

    private var enabledToggle: some View {
        Toggle("Застосовувати словник замін", isOn: $enabled)
            .accessibilityLabel("Застосовувати словник замін")
            .accessibilityValue(enabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
            .accessibilityHint("Увімкнено: базові та власні заміни застосовуються під час читання. Вимкнено: словник не змінює текст.")
    }

    private var addButton: some View {
        Button { isAddingEntry = true } label: {
            Label("Додати", systemImage: "plus")
        }
        .accessibilityLabel("Додати запис до словника замін")
        .accessibilityHint("Відкрити форму нового слова або заміни.")
    }

    private func bundledEntryButton(_ entry: AbbreviationDictionaryEntry) -> some View {
        Button { editingEntry = entry } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.abbreviation).font(.headline)
                Text(String(format: NSLocalizedString("читати як %@", comment: ""), entry.replacement)).foregroundColor(.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(format: NSLocalizedString("Базова заміна: %@, читати як %@", comment: ""), entry.abbreviation, entry.replacement))
        .accessibilityHint("Створити власне перевизначення цього правила")
    }

    @ViewBuilder
    private var exchangeRows: some View {
        if let shareURL {
            ShareLink(item: shareURL) {
                Label("Поділитися словником", systemImage: "square.and.arrow.up")
            }
            .accessibilityLabel("Поділитися словником")
            .accessibilityHint("Відкриває системне меню, щоб надіслати файл власних скорочень.")
        } else {
            ProgressView("Підготовка файлу словника")
                .accessibilityLabel("Підготовка файлу словника")
        }

        Button {
            isImporting = true
        } label: {
            Label("Завантажити словник із файлу", systemImage: "square.and.arrow.down")
        }
        .accessibilityLabel("Завантажити словник із файлу")
        .accessibilityHint("Відкрити системний вибір текстового файлу словника.")
    }

    private func readImportFile(_ url: URL) {
        DispatchQueue.global(qos: .userInitiated).async {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let result: Result<AbbreviationDictionaryImportPreview, AbbreviationDictionaryError>
            do {
                result = AbbreviationDictionary.importPreview(from: try Data(contentsOf: url))
            } catch {
                result = .failure(.unreadableFile)
            }
            DispatchQueue.main.async {
                switch result {
                case let .success(preview): self.pendingImport = preview
                case let .failure(error): self.reportMessage(error.localizedDescription)
                }
            }
        }
    }
}

private struct AbbreviationDictionaryEditorView: View {
    let entry: AbbreviationDictionaryEntry?
    let save: (String?, String, String) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var abbreviation: String
    @State private var replacement: String
    @FocusState private var focusedField: Field?
    @AccessibilityFocusState private var accessibilityFocusedField: Field?

    private enum Field {
        case abbreviation
        case replacement
    }

    init(entry: AbbreviationDictionaryEntry?, save: @escaping (String?, String, String) -> Bool) {
        self.entry = entry
        self.save = save
        _abbreviation = State(initialValue: entry?.abbreviation ?? "")
        _replacement = State(initialValue: entry?.replacement ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Слово або скорочення") {
                    TextField("наприклад: БПЛА", text: $abbreviation)
                        .focused($focusedField, equals: .abbreviation)
                        .accessibilityFocused($accessibilityFocusedField, equals: .abbreviation)
                        .accessibilityLabel("Слово або скорочення")
                        .accessibilityHint("Точний запис, який треба замінити.")
                }
                Section("Як читати") {
                    TextField("наприклад: безпілотний літальний апарат", text: $replacement)
                        .focused($focusedField, equals: .replacement)
                        .accessibilityFocused($accessibilityFocusedField, equals: .replacement)
                        .accessibilityLabel("Як читати")
                        .accessibilityHint("Слова, якими треба замінити скорочення.")
                }
                Section("Дії") {
                    Button("Зберегти") {
                        if save(entry?.abbreviation, abbreviation, replacement) { dismiss() }
                    }
                    .accessibilityHint("Зберегти запис і застосувати його без перезапуску VoiceOver.")

                    Button("Скасувати") { dismiss() }
                }
            }
            .navigationTitle(entry == nil ? NSLocalizedString("Новий запис", comment: "") : NSLocalizedString("Редагувати запис", comment: ""))
        }
        .onAppear {
            focusedField = .abbreviation
            DispatchQueue.main.async { accessibilityFocusedField = .abbreviation }
        }
    }
}

private struct AboutAcknowledgementView: View {
    var body: some View {
        List {
            Section("Застосунок") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("RHVoice UA")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text(appVersionText)
                        .foregroundColor(.secondary)
                }
                .textSelection(.enabled)
                .accessibilityElement(children: .combine)
            }

            Section("Підтримка проєкту") {
                Text(donorDisclaimerText)
                    .textSelection(.enabled)
                    .accessibilityLabel(donorDisclaimerText)
            }

            Section("Логотипи партнерів") {
                DonorLogosBarView()
            }

            Section {
                NavigationLink {
                    LicensesView()
                } label: {
                    Label("Ліцензії та атрибуція", systemImage: "doc.text")
                }
                .accessibilityLabel("Ліцензії та атрибуція")
                .accessibilityHint("Відкрити список ліцензій і авторів голосів.")
            }
        }
        .navigationTitle("Про застосунок")
#if os(macOS)
        .frame(minWidth: 520, minHeight: 520)
#endif
    }
}

private struct DonorLogosBarView: View {
    var body: some View {
        ZStack {
            Color.white
            Image("DonorLogosBar")
                .resizable()
                .scaledToFit()
                .padding(12)
                .accessibilityHidden(true)
        }
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 6))
#if os(macOS)
            .overlay {
                DonorLogosAccessibilityOverlay(label: donorLogosAccessibilityLabel)
            }
#else
            .accessibilityElement()
            .accessibilityLabel(donorLogosAccessibilityLabel)
            .accessibilityAddTraits(.isImage)
#endif
    }
}

#if os(macOS)
private struct DonorLogosAccessibilityOverlay: NSViewRepresentable {
    let label: String

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.image)
        view.setAccessibilityLabel(label)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        nsView.setAccessibilityLabel(label)
    }
}
#endif

private struct LicensesView: View {
    var body: some View {
        List {
            Section("Компоненти") {
                ForEach(licenseItems) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(String(format: NSLocalizedString("Ліцензія: %@", comment: ""), item.license))
                        Text(String(format: NSLocalizedString("Атрибуція: %@", comment: ""), item.attribution))
                        Text(item.note)
                            .foregroundColor(.secondary)
                        if let url = item.url {
                            // ⭐01.10.2026, збірка 240: зачитувалась
                            // і роль кнопки, і роль посилання. `Link` уже несе
                            // семантику посилання сам — наш `.accessibilityAddTraits(.isLink)`
                            // додавався ДРУГИМ, і VoiceOver називав обидві ролі.
                            // Прибрано; свій підпис лишаємо, бо він називає компонент.
                            Link("Відкрити ліцензію або проєкт", destination: url)
                                .accessibilityLabel(String(format: NSLocalizedString("Відкрити ліцензію для %@", comment: ""), item.title))
                        }
                    }
                    .textSelection(.enabled)
                    // ⭐01.10.2026, той самий аудит: до кожного заголовку підтягувався
                    // весь текст розділу. Причина — склеєний `.accessibilityLabel`
                    // на групі з `children: .contain`: спершу читався весь блок
                    // одним шматком, а потім він же по частинах. Підпис прибрано,
                    // `.contain` лишаємо — внутрішні елементи читаються окремо,
                    // а назва компонента вже позначена як заголовок вище.
                    .accessibilityElement(children: .contain)
                }
            }

            Section("Команда голосів") {
                Text("Голоси створені в межах проєкту «Синтезатор української мови». Контакти: facebook.com/syntezator, vp88.mobile@gmail.com, rhvoice.su.")
                    .textSelection(.enabled)
            }

            Section("Повні тексти ліцензій") {
                NavigationLink {
                    LicenseTextsView()
                } label: {
                    Label("Відкрити повні тексти", systemImage: "doc.text")
                }
                .accessibilityLabel("Відкрити повні тексти ліцензій")
                .accessibilityHint("Тексти всіх ліцензій, що постачаються разом із застосунком.")
            }

            Section("Правова інформація") {
                Text(legalNoticeText)
                    .textSelection(.enabled)
                    .accessibilityLabel(legalNoticeText)
                Link("Вихідний код застосунку", destination: sourceCodeURL)
                    .accessibilityLabel("Вихідний код застосунку на GitHub")
                    .accessibilityHint("Відкриває репозиторій із повним вихідним кодом.")
                Text(buildIdentityText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
                    .accessibilityLabel(buildIdentityText)
            }
        }
        .navigationTitle("Ліцензії")
#if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
#endif
    }
}

private struct VoiceOverHowToView: View {
    var body: some View {
        List {
            Section("Перед початком") {
                Text("У головному списку застосунку переконайтесь, що потрібні голоси RHVoice позначені як доступні. Кнопка «Прослухати» у налаштуваннях кожного голосу дає швидку перевірку звучання.")
                    .textSelection(.enabled)
            }

#if os(iOS)
            Section("iPhone або iPad") {
                NumberedInstructionList(items: [
                    NSLocalizedString("Відкрийте Параметри.", comment: ""),
                    NSLocalizedString("Перейдіть до Доступність.", comment: ""),
                    NSLocalizedString("Відкрийте VoiceOver.", comment: ""),
                    NSLocalizedString("Відкрийте Мовлення.", comment: ""),
                    NSLocalizedString("Натисніть Додати голос до ротора.", comment: ""),
                    NSLocalizedString("Виберіть мову Українська.", comment: ""),
                    NSLocalizedString("Знайдіть у списку RHVoice UA і розгорніть його подвійним дотиком.", comment: ""),
                    NSLocalizedString("Виберіть голос: Anatol, Iryna, Marianna, Natalia або Volodymyr.", comment: "")
                ])
                Text("У застосунку ці голоси підписані українськими літерами, наприклад «Анатол», а у VoiceOver — англійськими, «Anatol».")
                    .textSelection(.enabled)
            }
#else

            Section("Mac") {
                NumberedInstructionList(items: [
                    NSLocalizedString("Увімкніть VoiceOver: Command+F5.", comment: ""),
                    NSLocalizedString("Відкрийте Утиліту VoiceOver: VO+F8. Якщо клавіші F1–F12 у вас керують звуком і яскравістю, натисніть VO+Fn+F8.", comment: ""),
                    NSLocalizedString("Виберіть категорію Читання вголос, вкладку Голоси.", comment: ""),
                    NSLocalizedString("Натисніть кнопку додавання і виберіть мову Українська.", comment: ""),
                    NSLocalizedString("Розгорніть RHVoice UA.", comment: ""),
                    NSLocalizedString("Виберіть голос: Anatol, Iryna, Marianna, Natalia або Volodymyr.", comment: "")
                ])
                Text("У застосунку ці голоси підписані українськими літерами, наприклад «Анатол», а у VoiceOver — англійськими, «Anatol».")
                    .textSelection(.enabled)
            }
#endif

            Section("Якщо голос не з'явився") {
#if os(iOS)
                Text("Поверніться до цього застосунку, увімкніть потрібний голос у списку і знову відкрийте налаштування VoiceOver. Після оновлення застосунку може знадобитися повторно вибрати голос у системних налаштуваннях.")
                    .textSelection(.enabled)
#else
                Text("Вимкніть і знову увімкніть VoiceOver: Command+F5. Потім повторіть кроки. Після оновлення застосунку може знадобитися знову вибрати голос в Утиліті VoiceOver.")
                    .textSelection(.enabled)
#endif
            }
        }
        .navigationTitle("Як увімкнути голос")
#if os(macOS)
        .frame(minWidth: 560, minHeight: 560)
#endif
    }
}

#if os(macOS)
/// Mac: коротка інструкція (текст — `~/pravorhvoice/ІНСТРУКЦІЯ_RHVoice_UA_Mac_КОРОТКА_2026-10-09.md`,
/// шлях VoiceOver — довідка Apple uk-ua macOS 26). Стопкою, як інші екрани Mac:
/// заголовок розділу — окремий елемент-заголовок, абзац — окремий текст.
private struct MacGuideView: View {
    private struct GuideSection: Identifiable {
        let title: String
        let paragraphs: [String]
        var id: String { title }
    }

    private let sections: [GuideSection] = [
        GuideSection(title: "1. Як додати голос до VoiceOver", paragraphs: [
            "Відкрийте Утиліту VoiceOver: коли VoiceOver увімкнено, натисніть VO+F8. Якщо клавіші F1–F12 у вас керують звуком і яскравістю, натисніть VO+Fn+F8. Виберіть категорію Читання вголос, вкладку Голоси. Натисніть кнопку додавання, виберіть мову Українська, розгорніть RHVoice UA і виберіть голос: Anatol, Iryna, Marianna, Natalia або Volodymyr.",
            "Примітка. У застосунку голоси підписані українськими літерами: Анатол, Ірина, Маріанна, Наталія, Володимир.",
            "Перемикати додані голоси можна ротором голосів: утримуйте VO+Command+Shift, стрілкою вліво дійдіть до Голос, стрілкою вниз виберіть голос і відпустіть клавіші.",
            "Якщо голосів немає у списку, вимкніть і знову увімкніть VoiceOver (Command+F5) і повторіть."
        ]),
        GuideSection(title: "2. Як зробити голос основним", paragraphs: [
            "Відкрийте Утиліту VoiceOver, Читання вголос, Голоси. Натисніть назву основного голосу, потім Голос, розгорніть RHVoice UA, виберіть голос і натисніть Готово."
        ]),
        GuideSection(title: "3. Як змінити швидкість", paragraphs: [
            "Швидкість голосу змінюється як завжди у VoiceOver: повзунком Темп у параметрах голосу в Утиліті VoiceOver або клавішами: утримуйте VO+Command+Shift, стрілкою вправо дійдіть до швидкості, стрілками вгору і вниз змініть її.",
            "Якщо найбільшої швидкості VoiceOver замало, скористайтеся Прискорювачем. Він множить швидкість VoiceOver. У застосунку виберіть голос у списку і в пункті Прискорювач виберіть значення:",
            "Повільно — у 0,8 раза;",
            "Нормально — без змін;",
            "Трохи швидше — у 1,15 раза;",
            "Швидко — у 1,3 раза;",
            "Дуже швидко — у 1,5 раза.",
            "Точніше, кроком 0,05 від 0,8 до 1,6, — регулятором Детальний множник. Прискорювач налаштовується для кожного голосу окремо."
        ]),
        GuideSection(title: "4. Як додати англійський голос", paragraphs: [
            "Голоси: Ben, Raj — чоловічі; Clara, Sarah — жіночі. Для завантаження потрібен інтернет.",
            "У застосунку відкрийте Мови, Англійська і біля голосу натисніть Завантажити. Застосунок повідомить, коли голос завантажиться. Потім додайте голос до VoiceOver, як у розділі 1, тільки мову виберіть англійську.",
            "Для англійського тексту перемкніть голос ротором голосів, як у розділі 1."
        ]),
        GuideSection(title: "5. Після оновлення застосунку", paragraphs: [
            "Якщо голоси зникли з VoiceOver, вимкніть і знову увімкніть VoiceOver (Command+F5)."
        ]),
        GuideSection(title: "6. Числа, дати й номери", paragraphs: [
            "Налаштування — у головному вікні застосунку, розділ Читання:",
            "Читати дати словами;",
            "Читати час словами;",
            "Розгортати скорочення;",
            "Читати дроби словами;",
            "Обробляти телефонні номери;",
            "Читати номер: групами або по цифрах.",
            "Усі перемикачі спочатку увімкнені, номер читається групами."
        ]),
        GuideSection(title: "7. Як виправити наголос", paragraphs: [
            "У застосунку відкрийте Мій словник і натисніть Додати запис. У полі Слово як воно пишеться введіть слово, наприклад листопад. У полі Вимова поставте плюс перед наголошеною голосною: листоп+ад. Натисніть Зберегти.",
            "Щоб перевірити, знайдіть запис у списку і натисніть Перевірити слово."
        ]),
        GuideSection(title: "8. Як змінити читання слова або скорочення", paragraphs: [
            "У застосунку відкрийте Словник замін і натисніть Додати запис до словника замін. У полі Слово або скорочення введіть запис, наприклад ЄДРПОУ. У полі Як читати — як його вимовляти: є де ер пе о у. Натисніть Зберегти.",
            "Щоб змінити або видалити запис, знайдіть його у списку і натисніть Редагувати запис або Видалити.",
            "Перевіряйте заміну в іншому застосунку, наприклад у Нотатках. Кнопки прослуховування в RHVoice UA заміни не застосовують."
        ]),
        GuideSection(title: "9. Якщо щось не працює", paragraphs: [
            "Напишіть на rhvoice@pravovyboru.org. Вкажіть модель Mac і версію macOS, голос, застосунок, у якому читали текст, сам текст дослівно, і що мали почути, а що почули."
        ])
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sections) { section in
                    Text(verbatim: section.title)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, 12)
                        .padding(.top, 14)
                        .padding(.bottom, 6)

                    ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        Text(verbatim: paragraph)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                    }

                    if section.id != sections.last?.id {
                        Divider()
                            .padding(.top, 8)
                    }
                }
            }
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Довідка")
        .frame(minWidth: 560, minHeight: 560)
    }
}
#endif

private struct NumberedInstructionList: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(index + 1).")
                        .fontWeight(.semibold)
                        .frame(width: 26, alignment: .trailing)
                        .accessibilityHidden(true)
                    Text(item)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(format: NSLocalizedString("Крок %@: %@", comment: ""), String(index + 1), item))
            }
        }
        .textSelection(.enabled)
    }
}

private var appVersionText: String {
    let info = Bundle.main.infoDictionary ?? [:]
    let version = info["CFBundleShortVersionString"] as? String ?? "1.0"
    let build = info["CFBundleVersion"] as? String ?? "1"
    return String(format: NSLocalizedString("Версія %@, збірка %@", comment: ""), version, build)
}

private struct PersonalDictionaryEditorView: View {
    let entry: PersonalDictionaryEntry?
    let isPreviewPlaying: Bool
    let save: (UUID?, String, String) -> Bool
    let preview: (String) -> Void
    let stopPreview: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var displayWord: String
    @State private var stressedWord: String
    @FocusState private var focusedField: Field?
    @AccessibilityFocusState private var accessibilityFocusedField: Field?

    private enum Field {
        case displayWord
        case stressedWord
    }

    init(
        entry: PersonalDictionaryEntry?,
        isPreviewPlaying: Bool,
        save: @escaping (UUID?, String, String) -> Bool,
        preview: @escaping (String) -> Void,
        stopPreview: @escaping () -> Void
    ) {
        self.entry = entry
        self.isPreviewPlaying = isPreviewPlaying
        self.save = save
        self.preview = preview
        self.stopPreview = stopPreview
        _displayWord = State(initialValue: entry?.displayWord ?? "")
        _stressedWord = State(initialValue: entry?.stressedWord ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Слово") {
                    TextField("", text: $displayWord, prompt: Text("наприклад: листопад"))
                        .focused($focusedField, equals: .displayWord)
                        .accessibilityFocused($accessibilityFocusedField, equals: .displayWord)
                        .personalDictionaryTextInputSettings()
                        .accessibilityLabel("Слово як воно пишеться")
                        .accessibilityHint("Слово як пишеться.")
                    TextField("", text: $stressedWord, prompt: Text("наприклад: листоп+ад"))
                        .focused($focusedField, equals: .stressedWord)
                        .accessibilityFocused($accessibilityFocusedField, equals: .stressedWord)
                        .personalDictionaryTextInputSettings()
                        .accessibilityLabel("Вимова")
                        .accessibilityHint("Те саме слово зі знаком плюс перед наголошеною голосною, або інше слово чи фраза, як це читати.")
                    Text("Слово — як пишеться. Вимова — те саме слово зі знаком + перед наголошеною голосною, або інше слово чи фраза, як це читати.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .accessibilityLabel("Підказка: слово — як пишеться. Вимова — те саме слово зі знаком плюс перед наголошеною голосною, або інше слово чи фраза, як це читати.")
                }

                Section {
                    Button(isPreviewPlaying ? NSLocalizedString("Зупинити", comment: "") : NSLocalizedString("Прослухати", comment: "")) {
                        isPreviewPlaying ? stopPreview() : preview(stressedWord)
                    }
                    .disabled(stressedWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityAddTraits(.startsMediaSession)
                    .accessibilityLabel(isPreviewPlaying ? NSLocalizedString("Зупинити прослуховування", comment: "") : NSLocalizedString("Прослухати вимову", comment: ""))
                    .accessibilityHint("Промовляє введену вимову. Після збереження так само має звучати слово за словником.")
                }

                Section("Дії") {
                    Button("Зберегти") {
                        saveAndDismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityLabel("Зберегти запис")

                    Button("Скасувати") {
                        dismiss()
                    }
#if os(macOS)
                    .keyboardShortcut(.cancelAction)
#endif
                    .accessibilityLabel("Скасувати")
                }
            }
            .navigationTitle(entry == nil ? NSLocalizedString("Нове слово", comment: "") : NSLocalizedString("Редагування", comment: ""))
        }
        .onAppear {
            focusedField = .displayWord
            DispatchQueue.main.async { accessibilityFocusedField = .displayWord }
        }
#if os(macOS)
        .frame(minWidth: 420, minHeight: 300)
#endif
    }

    private func saveAndDismiss() {
        if save(entry?.id, displayWord, stressedWord) {
            dismiss()
        }
    }
}

private extension View {
    func personalDictionaryTextInputSettings() -> some View {
#if os(iOS)
        self
            .autocorrectionDisabled(true)
            .textContentType(.none)
#else
        self
            .autocorrectionDisabled(true)
#endif
    }
}

private struct VoiceSettingsScreen: View {
    let voice: VoiceDefinition
    @Binding var settings: VoiceSettingsState
    @Binding var isEnabled: Bool
    let isPreviewPlaying: Bool
    let playSample: () -> Void
    let stopPreview: () -> Void

    var body: some View {
        Form {
            Section {
                Toggle("Зробити голос доступним", isOn: $isEnabled)
                    .accessibilityLabel(String(format: NSLocalizedString("Зробити голос %@ доступним", comment: ""), voice.displayName))
                    .accessibilityValue(isEnabled ? NSLocalizedString("Увімкнено", comment: "") : NSLocalizedString("Вимкнено", comment: ""))
                    .accessibilityHint("Керує доступністю цього голосу для VoiceOver.")
            }

            Section("Налаштування голосу") {
                Picker("Прискорювач", selection: acceleratorPresetBinding) {
                    ForEach(acceleratorPresets) { preset in
                        Text(preset.title).tag(preset.multiplier)
                    }
                }
                .accessibilityHint(String(format: NSLocalizedString("Вибирає готовий множник темпу для голосу %@. Нормально не змінює системну швидкість VoiceOver.", comment: ""), voice.displayName))

                sliderRow(
                    title: NSLocalizedString("Детальний множник", comment: ""),
                    value: settingBinding(\.speedMultiplier),
                    range: 0.8...1.6,
                    step: 0.05,
                    valueText: multiplierText(settings.speedMultiplier),
                    hint: String(format: NSLocalizedString("Точно налаштовує множник темпу для голосу %@. 1.0x не змінює системну швидкість VoiceOver.", comment: ""), voice.displayName)
                )

                Picker("Пауза після розділових знаків", selection: sentencePauseStrengthBinding) {
                    ForEach(RHVoicePauseStrength.allCases, id: \.self) { strength in
                        Text(strength.displayName).tag(strength)
                    }
                }
                .accessibilityHint(String(format: NSLocalizedString("Встановлює паузу після крапки, коми, знаку оклику та знаку питання для голосу %@.", comment: ""), voice.displayName))

                sliderRow(
                    title: NSLocalizedString("Проміжок між словами", comment: ""),
                    value: settingBinding(\.wordGap),
                    range: 0...300,
                    step: 10,
                    valueText: String(format: NSLocalizedString("%@ мс", comment: ""), String(Int(settings.wordGap))),
                    hint: String(format: NSLocalizedString("Додає проміжок між словами для голосу %@.", comment: ""), voice.displayName)
                )

                sliderRow(
                    title: NSLocalizedString("Гучність голосу", comment: ""),
                    value: settingBinding(\.voiceVolume),
                    range: ContentViewModel.voiceVolumeRange,
                    step: 0.05,
                    valueText: "\(Int((settings.voiceVolume * 100).rounded()))%",
                    hint: String(format: NSLocalizedString("Робить голос %@ гучнішим або тихішим відносно гучності VoiceOver. 100%% не змінює гучність.", comment: ""), voice.displayName)
                )
            }

            Section {
                Button(isPreviewPlaying ? NSLocalizedString("Зупинити", comment: "") : NSLocalizedString("Прослухати", comment: "")) {
                    isPreviewPlaying ? stopPreview() : playSample()
                }
                .accessibilityAddTraits(.startsMediaSession)
                .accessibilityLabel(isPreviewPlaying ? NSLocalizedString("Зупинити прослуховування", comment: "") : String(format: NSLocalizedString("Прослухати голос %@", comment: ""), NSLocalizedString(voice.displayName, comment: "")))
                .accessibilityHint("Промовляє стандартну тестову фразу цим голосом.")
            }
        }
        .navigationTitle(NSLocalizedString(voice.displayName, comment: ""))
#if os(macOS)
        // Типовий стиль Mac ставив форму посередині вікна, а повзунки
        // впиралися в правий край і обрізали підпис значення.
        .formStyle(.grouped)
        .frame(minWidth: 460, minHeight: 520)
#endif
    }

    private func settingBinding(_ keyPath: WritableKeyPath<VoiceSettingsState, Double>) -> Binding<Double> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { newValue in
                settings.useCustomSettings = true
                settings[keyPath: keyPath] = newValue
            }
        )
    }

    private var sentencePauseStrengthBinding: Binding<RHVoicePauseStrength> {
        Binding(
            get: { settings.sentencePauseStrength },
            set: { newValue in
                settings.useCustomSettings = true
                settings.sentencePauseStrength = newValue
            }
        )
    }

    private func baselinePercentBinding(_ keyPath: WritableKeyPath<VoiceSettingsState, Double>) -> Binding<Double> {
        Binding(
            get: { percentFromBaselineMultiplier(settings[keyPath: keyPath]) },
            set: { newPercent in
                settings.useCustomSettings = true
                settings[keyPath: keyPath] = baselineMultiplierFromPercent(newPercent)
            }
        )
    }

    private func baselinePercentText(_ value: Double) -> String {
        "\(Int(percentFromBaselineMultiplier(value).rounded()))%"
    }

    private var acceleratorPresetBinding: Binding<Double> {
        Binding(
            get: { nearestAcceleratorPreset(for: settings.speedMultiplier).multiplier },
            set: { newValue in
                settings.useCustomSettings = true
                settings.speedMultiplier = min(max(newValue, 0.8), 1.6)
            }
        )
    }

    private func multiplierText(_ value: Double) -> String {
        String(format: "%.2fx", min(max(value, 0.8), 1.6))
    }

    private func nearestAcceleratorPreset(for value: Double) -> AcceleratorPreset {
        acceleratorPresets.min { lhs, rhs in
            abs(lhs.multiplier - value) < abs(rhs.multiplier - value)
        } ?? acceleratorPresets[2]
    }

    private func percentFromBaselineMultiplier(_ value: Double) -> Double {
        let clamped = min(max(value, 0.5), 2.0)
        if clamped <= 1.0 {
            return min(max((clamped - 0.5) / 0.5 * 50.0, 0.0), 50.0)
        }
        return min(max(50.0 + (clamped - 1.0) * 50.0, 50.0), 100.0)
    }

    private func baselineMultiplierFromPercent(_ percent: Double) -> Double {
        let clamped = min(max(percent, 0.0), 100.0)
        if clamped <= 50.0 {
            return 0.5 + (clamped / 50.0) * 0.5
        }
        return 1.0 + ((clamped - 50.0) / 50.0)
    }

    @ViewBuilder
    private func sliderRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        valueText: String,
        hint: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text(valueText)
                    .foregroundColor(.secondary)
            }
            .accessibilityHidden(true)

            Slider(value: value, in: range, step: step)
                .accessibilityLabel(title)
                .accessibilityValue(valueText)
                .accessibilityHint(hint)
        }
    }
}

private func voiceSettingsKeyPrefix(for identifier: String) -> String {
    "voiceSettings.\(identifier)"
}

private func announce(_ message: String) {
    #if os(macOS)
    let userInfo: [NSAccessibility.NotificationUserInfoKey: Any] = [
        .announcement: message,
        .priority: NSAccessibilityPriorityLevel.high.rawValue
    ]
    NSAccessibility.post(
        element: NSApp,
        notification: .announcementRequested,
        userInfo: userInfo
    )
#elseif os(iOS)
    // SwiftUI applies a Toggle/Navigation update after its action.  Posting in
    // that same run-loop turn is regularly swallowed by VoiceOver, especially
    // in a List.  Let the focused control publish its new value first, then
    // speak the result while that focus is still meaningful.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
        UIAccessibility.post(notification: .announcement, argument: message)
    }
#endif
}

#Preview {
    ContentView()
}
