import CoreFoundation
import Foundation

/// A plain-text replacement dictionary, deliberately separate from RHVoice's
/// stress dictionary. It expands whole abbreviations before text reaches the
/// engine; it never contains number-dependent grammar.
struct AbbreviationDictionaryEntry: Codable, Identifiable, Equatable {
    let abbreviation: String
    let replacement: String

    var id: String { abbreviation }
}

struct AbbreviationDictionaryFileSignature: Equatable {
    let exists: Bool
    let modificationDate: Date?
    let size: Int64
}

enum AbbreviationDictionaryError: LocalizedError, Equatable {
    case emptyAbbreviation
    case emptyReplacement
    case appGroupUnavailable
    case unreadableFile
    case fileTooLarge
    case emptyImport

    var errorDescription: String? {
        switch self {
        case .emptyAbbreviation:
            return NSLocalizedString("Поле «Скорочення» не може бути порожнім.", comment: "")
        case .emptyReplacement:
            return NSLocalizedString("Поле «Як читати» не може бути порожнім.", comment: "")
        case .appGroupUnavailable:
            return NSLocalizedString("Не вдалося відкрити спільне сховище App Group.", comment: "")
        case .unreadableFile:
            return NSLocalizedString("Файл словника не вдалося прочитати. Працює базовий словник.", comment: "")
        case .fileTooLarge:
            return NSLocalizedString("Файл словника завеликий. Максимальний розмір — 1 МБ.", comment: "")
        case .emptyImport:
            return NSLocalizedString("У файлі немає коректних записів. Мій словник не змінено.", comment: "")
        }
    }
}

enum AbbreviationDictionaryImportMode {
    case add
    case replace
}

struct AbbreviationDictionaryImportPreview {
    let entries: [AbbreviationDictionaryEntry]
    let skippedLines: Int
}

struct AbbreviationDictionaryImportSummary: Equatable {
    let added: Int
    let updated: Int
    let skipped: Int

    var spokenDescription: String {
        String(format: NSLocalizedString("Словник завантажено: додано %@, оновлено %@, пропущено %@.", comment: ""), String(added), String(updated), String(skipped))
    }
}

enum AbbreviationDictionary {
    static let dictionaryFileName = "abbreviation_dictionary.txt"
    static let maximumImportBytes = 1_024 * 1_024
    static let maximumImportedEntries = 5_000
    static let changeNotificationName = RHVoiceSharedSettings.abbreviationDictionaryChangedNotificationName

    /// The resource is also included in both app bundles for people who want a
    /// visible shipped example. This immutable fallback means a damaged bundle
    /// or App Group can never silence the speech provider.
    static let bundledEntries: [AbbreviationDictionaryEntry] = [
        entry("пн", "понеділок"), entry("вт", "вівторок"), entry("ср", "середа"),
        entry("чт", "четвер"), entry("пт", "п'ятниця"), entry("сб", "субота"), entry("нд", "неділя"),
        entry("січ.", "січня"), entry("лют.", "лютого"), entry("бер.", "березня"),
        entry("квіт.", "квітня"), entry("трав.", "травня"), entry("черв.", "червня"),
        entry("лип.", "липня"), entry("серп.", "серпня"), entry("вер.", "вересня"),
        entry("жовт.", "жовтня"), entry("лист.", "листопада"), entry("груд.", "грудня"),
        entry("LTE", "ел те е"), entry("VPN", "ве пе ен"), entry("USB", "ю ес бе"),
        entry("Wi-Fi", "вай-фай"), entry("GPS", "джі пі ес"), entry("SMS", "ес ем ес"),
        entry("PDF", "пе де еф"), entry("USB-C", "ю ес бе сі"),
        entry("грн", "гривні"), entry("вул.", "вулиця"), entry("буд.", "будинок"), entry("кв.", "квартира"),
        // 19.10.2026, рішення за корпусом 2.2: лише однозначні скорочення.
        // «м.» (місто / метр) і «тис.» (форма залежить від числа) навмисно НЕ тут.
        // «обл.» (область / обласний) і «оф.» (офіс / офіційний) — теж неоднозначні.
        entry("просп.", "проспект"), entry("пл.", "площа"),
        entry("пров.", "провулок"), entry("тел.", "телефон"),
        entry("т. зв.", "так званий"), entry("т. ін.", "таке інше"), entry("т. д.", "так далі"),
        entry("напр.", "наприклад"), entry("див.", "дивись")
    ]

    /// Варіанти написання тих самих скорочень. Для латинських ключів звірка
    /// РЕГІСТРОЗАЛЕЖНА (див. sameKey), тому «WiFi» і «WI-FI» не знаходились —
    /// так не читався вай-фай у системному тексті.
    /// Рішення 26.09.2026: розширювати КЛЮЧІ, а не переписувати риски в
    /// тексті — інакше при посимвольному читанні людина почує не той знак.
    /// Цей список навмисно НЕ показується на екрані «Базові заміни».
    static let variantEntries: [AbbreviationDictionaryEntry] = [
        entry("WiFi", "вай-фай"), entry("WIFI", "вай-фай"),
        entry("wifi", "вай-фай"), entry("wi-fi", "вай-фай"),
        entry("WI-FI", "вай-фай"), entry("Wi-fi", "вай-фай"),
        // нерозривний дефіс U+2011 і коротке тире U+2013 — трапляються в
        // системних написах, візуально не відрізняються від звичайного дефіса
        entry("Wi\u{2011}Fi", "вай-фай"), entry("Wi\u{2013}Fi", "вай-фай"),
        entry("USB-А", "ю ес бе а"), entry("usb", "ю ес бе"),
        // 19.10.2026 (корпус 2.2): «Wi Fi» з пробілом і змішаний регістр «Usb», «Lte».
        entry("Wi Fi", "вай-фай"), entry("WI FI", "вай-фай"), entry("wi fi", "вай-фай"),
        entry("Usb", "ю ес бе"), entry("Lte", "ел те е"), entry("lte", "ел те е"),
        // Великі абревіатури, які рушій сам читає словом («API» → «апі», «ID» → «ід»):
        // тег «по літерах» до нього не доходить. Назви літер — англійські, як рушій
        // читає решту абревіатур («HTML» → «ейч ті ем ел»). GIF навмисно немає —
        // його часто кажуть словом; рішення за корпусом 2.2, 19.10.2026.
        entry("API", "ей пі ай"), entry("ID", "ай ді"), entry("EU", "і ю"), entry("IT", "ай ті"),
        entry("VPN-", "ве пе ен "), entry("vpn", "ве пе ен")
    ]

    /// Те, що реально бере участь у заміні: видимі базові плюс приховані варіанти.
    static var matchableBundledEntries: [AbbreviationDictionaryEntry] {
        bundledEntries + variantEntries
    }

    static func loadEntries() -> Result<[AbbreviationDictionaryEntry], AbbreviationDictionaryError> {
        guard let url = dictionaryURL() else { return .failure(.appGroupUnavailable) }
        guard FileManager.default.fileExists(atPath: url.path) else { return .success([]) }
        guard let data = try? Data(contentsOf: url) else { return .failure(.unreadableFile) }
        return entries(from: data)
    }

    static func fileSignature() -> AbbreviationDictionaryFileSignature {
        guard let url = dictionaryURL(), FileManager.default.fileExists(atPath: url.path) else {
            return AbbreviationDictionaryFileSignature(exists: false, modificationDate: nil, size: 0)
        }
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return AbbreviationDictionaryFileSignature(exists: true, modificationDate: values?.contentModificationDate, size: Int64(values?.fileSize ?? 0))
    }

    static func save(entries: [AbbreviationDictionaryEntry]) throws {
        guard let url = dictionaryURL() else { throw AbbreviationDictionaryError.appGroupUnavailable }
        let normalized = normalizedEntries(entries)
        let text = normalized.map(dictionaryLine).joined(separator: "\n")
        let body = text.isEmpty ? "" : text + "\n"
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(body.utf8).write(to: url, options: [.atomic])
        try (url as NSURL).setResourceValue(FileProtectionType.none, forKey: .fileProtectionKey)
        RHVoiceDarwinNotifications.notifyAbbreviationDictionaryChanged()
    }

    static func addEntry(abbreviation: String, replacement: String) throws {
        var entries = try loadEntries().get()
        let entry = try validatedEntry(abbreviation: abbreviation, replacement: replacement)
        entries.removeAll { sameKey($0.abbreviation, entry.abbreviation) }
        entries.append(entry)
        try save(entries: entries)
    }

    static func updateEntry(oldAbbreviation: String, abbreviation: String, replacement: String) throws {
        var entries = try loadEntries().get()
        let entry = try validatedEntry(abbreviation: abbreviation, replacement: replacement)
        entries.removeAll { sameKey($0.abbreviation, oldAbbreviation) || sameKey($0.abbreviation, entry.abbreviation) }
        entries.append(entry)
        try save(entries: entries)
    }

    static func removeEntry(abbreviation: String) throws {
        var entries = try loadEntries().get()
        entries.removeAll { sameKey($0.abbreviation, abbreviation) }
        try save(entries: entries)
    }

    static func parse(text: String) -> [AbbreviationDictionaryEntry] {
        var result = [AbbreviationDictionaryEntry]()
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#"), let split = separatorRange(in: line) else { continue }
            let left = String(line[..<split.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let right = String(line[split.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !left.isEmpty, !right.isEmpty else { continue }
            result.removeAll { sameKey($0.abbreviation, left) }
            result.append(entry(left, right))
        }
        return result
    }

    static func entries(from data: Data) -> Result<[AbbreviationDictionaryEntry], AbbreviationDictionaryError> {
        guard let text = String(data: data, encoding: .utf8) else { return .failure(.unreadableFile) }
        return .success(parse(text: text))
    }

    static func importPreview(from data: Data) -> Result<AbbreviationDictionaryImportPreview, AbbreviationDictionaryError> {
        guard data.count <= maximumImportBytes else { return .failure(.fileTooLarge) }
        guard let text = String(data: data, encoding: .utf8) else { return .failure(.unreadableFile) }
        var entries = [AbbreviationDictionaryEntry]()
        var skipped = 0
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            guard let split = separatorRange(in: line) else { skipped += 1; continue }
            let left = String(line[..<split.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let right = String(line[split.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !left.isEmpty, !right.isEmpty else { skipped += 1; continue }
            if entries.contains(where: { sameKey($0.abbreviation, left) }) { skipped += 1 }
            entries.removeAll { sameKey($0.abbreviation, left) }
            entries.append(entry(left, right))
            if entries.count > maximumImportedEntries { return .failure(.fileTooLarge) }
        }
        guard !entries.isEmpty else { return .failure(.emptyImport) }
        return .success(AbbreviationDictionaryImportPreview(entries: entries, skippedLines: skipped))
    }

    static func applyImport(
        _ preview: AbbreviationDictionaryImportPreview,
        to existing: [AbbreviationDictionaryEntry],
        mode: AbbreviationDictionaryImportMode
    ) -> (entries: [AbbreviationDictionaryEntry], summary: AbbreviationDictionaryImportSummary) {
        guard case .add = mode else {
            return (preview.entries, AbbreviationDictionaryImportSummary(added: preview.entries.count, updated: 0, skipped: preview.skippedLines))
        }
        var result = normalizedEntries(existing)
        var added = 0
        var updated = 0
        for entry in preview.entries {
            if result.contains(where: { sameKey($0.abbreviation, entry.abbreviation) }) { updated += 1 } else { added += 1 }
            result.removeAll { sameKey($0.abbreviation, entry.abbreviation) }
            result.append(entry)
        }
        return (result, AbbreviationDictionaryImportSummary(added: added, updated: updated, skipped: preview.skippedLines))
    }

    static func makeExportFile(entries: [AbbreviationDictionaryEntry], now: Date = Date()) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let date = formatter.string(from: now)
        let fileName = "rhvoice-скорочення-\(date).txt"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        let normalized = normalizedEntries(entries)
        let header = [
            "# RHVoice Ukrainian — словник замін",
            "# Експортовано: \(date)",
            "# Власних записів: \(normalized.count)",
            "# Формат: скорочення = заміна",
            ""
        ]
        let body = header.joined(separator: "\n") + normalized.map { "\($0.abbreviation) = \($0.replacement)" }.joined(separator: "\n") + "\n"
        try Data(body.utf8).write(to: url, options: [.atomic])
        return url
    }

    static func mergedEntries(userEntries: [AbbreviationDictionaryEntry]) -> [AbbreviationDictionaryEntry] {
        var merged = matchableBundledEntries
        for entry in normalizedEntries(userEntries) {
            merged.removeAll { sameKey($0.abbreviation, entry.abbreviation) }
            merged.append(entry)
        }
        return merged
    }

    static func dictionaryLine(for entry: AbbreviationDictionaryEntry) -> String {
        "\(entry.abbreviation)\t\(entry.replacement)"
    }

    private static func validatedEntry(abbreviation: String, replacement: String) throws -> AbbreviationDictionaryEntry {
        let left = abbreviation.trimmingCharacters(in: .whitespacesAndNewlines)
        let right = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !left.isEmpty else { throw AbbreviationDictionaryError.emptyAbbreviation }
        guard !right.isEmpty else { throw AbbreviationDictionaryError.emptyReplacement }
        return entry(left, right)
    }

    private static func normalizedEntries(_ entries: [AbbreviationDictionaryEntry]) -> [AbbreviationDictionaryEntry] {
        var result = [AbbreviationDictionaryEntry]()
        for entry in entries {
            guard let valid = try? validatedEntry(abbreviation: entry.abbreviation, replacement: entry.replacement) else { continue }
            result.removeAll { sameKey($0.abbreviation, valid.abbreviation) }
            result.append(valid)
        }
        return result
    }

    private static func separatorRange(in line: String) -> Range<String.Index>? {
        if let tab = line.range(of: "\t") { return tab }
        if let arrow = line.range(of: "=>") { return arrow }
        return line.range(of: "=")
    }

    private static func sameKey(_ lhs: String, _ rhs: String) -> Bool {
        containsLatin(lhs) || containsLatin(rhs) ? lhs == rhs : lhs.caseInsensitiveCompare(rhs) == .orderedSame
    }

    private static func containsLatin(_ value: String) -> Bool {
        value.unicodeScalars.contains { (65...90).contains($0.value) || (97...122).contains($0.value) }
    }

    private static func entry(_ abbreviation: String, _ replacement: String) -> AbbreviationDictionaryEntry {
        AbbreviationDictionaryEntry(abbreviation: abbreviation, replacement: replacement)
    }

    private static func dictionaryURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: RHVoiceSharedSettings.appGroupID)?
            .appendingPathComponent(dictionaryFileName)
    }
}

/// Precompiled two-regex matcher. Building it is intentionally off the speech
/// path; per utterance it executes at most two regex scans after cheap exits.
struct AbbreviationDictionaryMatcher {
    private let cyrillicRegex: NSRegularExpression?
    private let latinRegex: NSRegularExpression?
    private let cyrillicReplacements: [String: String]
    private let latinReplacements: [String: String]
    private let firstCharacters: Set<Character>
    private let minimumKeyLength: Int

    init(entries: [AbbreviationDictionaryEntry]) {
        let ordered = entries.sorted { $0.abbreviation.count > $1.abbreviation.count }
        let cyrillic = ordered.filter { !Self.containsLatin($0.abbreviation) }
        let latin = ordered.filter { Self.containsLatin($0.abbreviation) }
        cyrillicReplacements = Dictionary(uniqueKeysWithValues: cyrillic.map { ($0.abbreviation.lowercased(), $0.replacement) })
        latinReplacements = Dictionary(uniqueKeysWithValues: latin.map { ($0.abbreviation, $0.replacement) })
        firstCharacters = Set(ordered.compactMap { $0.abbreviation.first }.map { String($0).lowercased().first ?? $0 })
        minimumKeyLength = ordered.map(\.abbreviation.count).min() ?? .max
        cyrillicRegex = Self.makeRegex(keys: cyrillic.map(\.abbreviation), options: [.caseInsensitive])
        latinRegex = Self.makeRegex(keys: latin.map(\.abbreviation), options: [])
    }

    var isEmpty: Bool { minimumKeyLength == .max }

    func replace(in text: String, shouldReplace: (String, Range<String.Index>, String) -> Bool) -> String {
        guard !isEmpty, text.count >= minimumKeyLength,
              text.lowercased().contains(where: { firstCharacters.contains($0) }) else { return text }
        var result = replace(in: text, regex: cyrillicRegex, replacements: cyrillicReplacements, normalizeKey: { $0.lowercased() }, shouldReplace: shouldReplace)
        result = replace(in: result, regex: latinRegex, replacements: latinReplacements, normalizeKey: { $0 }, shouldReplace: shouldReplace)
        return result
    }

    private func replace(in text: String, regex: NSRegularExpression?, replacements: [String: String], normalizeKey: (String) -> String, shouldReplace: (String, Range<String.Index>, String) -> Bool) -> String {
        guard let regex, !replacements.isEmpty else { return text }
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text))
        return matches.reversed().reduce(into: text) { source, match in
            guard let range = Range(match.range, in: source) else { return }
            let key = String(source[range])
            guard let replacement = replacements[normalizeKey(key)], shouldReplace(key, range, source) else { return }
            // «вул.Шевченка» → «вулиця Шевченка», а не «вулицяШевченка»: рушій
            // ділить слова лише за пробілами.
            let gluedToNext = key.hasSuffix(".") && range.upperBound < source.endIndex
                && (source[range.upperBound].isLetter || source[range.upperBound].isNumber)
            source.replaceSubrange(range, with: gluedToNext ? replacement + " " : replacement)
        }
    }

    private static func makeRegex(keys: [String], options: NSRegularExpression.Options) -> NSRegularExpression? {
        guard !keys.isEmpty else { return nil }
        // 19.10.2026 (корпус 2.2): «вул.Шевченка», «буд.5», «кв.12» пишуть без
        // пробілу. У ключа з крапкою в кінці межу слова вже показує сама крапка,
        // тож праворуч дозволено літеру чи цифру. Решта ключів — як і раніше.
        // Порядок альтернатив (довші спершу) зберігається, бо кожна несе свою межу.
        let alternatives = keys.map { key -> String in
            let escaped = NSRegularExpression.escapedPattern(for: key)
            return key.hasSuffix(".") ? escaped : escaped + "(?![\\p{L}\\p{N}])"
        }.joined(separator: "|")
        return try? NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}])(?:\(alternatives))", options: options)
    }

    private static func containsLatin(_ value: String) -> Bool {
        value.unicodeScalars.contains { (65...90).contains($0.value) || (97...122).contains($0.value) }
    }
}

/// Що кеш зробив з однією спробою перечитати файл словника.
/// Винесено в окремий тип, щоб поведінку при ПОМИЛЦІ читання перевіряв
/// тест, а не лише очі: саме вона нас і підвела (див. `apply`).
enum AbbreviationDictionaryReloadDecision: Equatable {
    case applied(entryCount: Int)
    case keptPreviousAfterReadFailure
}

/// The provider only reads an in-memory snapshot on the speech path. A Darwin
/// notification schedules App Group I/O in the background, so a bad container
/// cannot freeze VoiceOver and an updated dictionary applies without restart.
///
/// ⭐14.09.2026. Раніше помилка читання файлу мовчки перетворювалася на ПОРОЖНІЙ словник,
/// і підпис файлу при цьому запам'ятовувався як оброблений — користувацькі
/// заміни зникали назавжди, доки людина не перезапише файл вручну (збірка 231). Тепер невдача не запам'ятовується, а повтор іде
/// у ФОНІ і не частіше за кулдаун: шлях мовлення не має чекати свідомо збійне читання
/// (інакше при постійному збої мовлення гальмувало б на кожному
/// шматку фрази).
final class AbbreviationDictionaryCache {
    static let shared = AbbreviationDictionaryCache()

    private let queue = DispatchQueue(label: "com.rhvoice.UkrainianVoices.abbreviation-dictionary", qos: .utility)
    private let lock = NSLock()
    private var cachedEntries: [AbbreviationDictionaryEntry]
    private var matcher: AbbreviationDictionaryMatcher
    private var observing = false
    private var cachedSignature = AbbreviationDictionaryFileSignature(exists: false, modificationDate: nil, size: 0)
    /// Коли остання спроба читання ЗАКІНЧИЛАСЯ ПОМИЛКОЮ. Поки тут не nil,
    /// кеш вважає себе у стані збою: підпис «змінився» буде істинним
    /// завжди (ми його не запам'ятали), тому рішення ухвалює лише кулдаун.
    private var lastFailedReloadAt: Date?
    /// Чи йде перечитування просто зараз. Без цього прапорця кожен наступний
    /// шматок фрази ставив би в чергу ще одну роботу, поки перша висить.
    private var reloadInFlight = false
    /// Частіше за це не перечитуємо після невдачі: файл читається на шляху мовлення,
    /// а збій може бути постійним (битий файл, закритий контейнер).
    private static let readRetryCooldown: TimeInterval = 2

    private let loadEntries: () -> Result<[AbbreviationDictionaryEntry], AbbreviationDictionaryError>
    private let readSignature: () -> AbbreviationDictionaryFileSignature
    private let now: () -> Date
    /// Лише для тестів: скільки разів кеш справді ходив читати файл.
    private(set) var readAttemptCount = 0

    init(
        loadEntries: @escaping () -> Result<[AbbreviationDictionaryEntry], AbbreviationDictionaryError> = { AbbreviationDictionary.loadEntries() },
        readSignature: @escaping () -> AbbreviationDictionaryFileSignature = { AbbreviationDictionary.fileSignature() },
        now: @escaping () -> Date = { Date() }
    ) {
        self.loadEntries = loadEntries
        self.readSignature = readSignature
        self.now = now
        self.cachedEntries = AbbreviationDictionary.matchableBundledEntries
        self.matcher = AbbreviationDictionaryMatcher(entries: AbbreviationDictionary.matchableBundledEntries)
    }

    deinit {
        // Спостерігач реєструється без утримання self; без зняття в Darwin-центрі
        // лишився б висячий вказівник (стосується і тестового init).
        CFNotificationCenterRemoveEveryObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque()
        )
    }

    func start() {
        lock.lock()
        let shouldStart = !observing
        observing = true
        lock.unlock()
        guard shouldStart else { return }
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            Self.notificationCallback,
            AbbreviationDictionary.changeNotificationName as CFString,
            nil,
            .deliverImmediately
        )
        reloadSynchronously(source: "extension-start")
    }

    func entries() -> [AbbreviationDictionaryEntry] {
        start()
        reloadIfFileChanged()
        lock.lock(); defer { lock.unlock() }
        return cachedEntries
    }

    func replace(in text: String, shouldReplace: (String, Range<String.Index>, String) -> Bool) -> String {
        start()
        reloadIfFileChanged()
        lock.lock(); let matcher = matcher; lock.unlock()
        return matcher.replace(in: text, shouldReplace: shouldReplace)
    }

    func refreshAsync() {
        queue.async { [weak self] in
            guard let self else { return }
            self.reloadNow(source: "darwin-notification")
        }
    }

    func reloadIfFileChanged() {
        let signature = readSignature()
        lock.lock()
        let changed = signature != cachedSignature
        let failedAt = lastFailedReloadAt
        let inFlight = reloadInFlight
        lock.unlock()

        // Перечитування вже йде — другий захід лише наплодив би роботу.
        guard !inFlight else { return }

        if let failedAt {
            // ⚠️ У стані збою `changed` ЗАВЖДИ істинне: підпис ми навмисно
            // не запам'ятали. Тому вирішує лише кулдаун, інакше читання файлу
            // траплялося б на кожен шматок фрази.
            guard now().timeIntervalSince(failedAt) >= Self.readRetryCooldown else { return }
            beginReload(source: "retry-after-read-failure", waitForResult: false)
            return
        }

        guard changed else { return }
        beginReload(source: "signature-change", waitForResult: true)
    }

    private func reloadSynchronously(source: String) {
        beginReload(source: source, waitForResult: true)
    }

    /// Ставить ОДНЕ перечитування. `waitForResult` чекає на нього короткий час —
    /// так робиться лише тоді, коли файл чесно змінився. Після збою читання чекати
    /// не можна: збій може бути постійним, а це шлях мовлення.
    private func beginReload(source: String, waitForResult: Bool) {
        lock.lock()
        if reloadInFlight {
            lock.unlock()
            return
        }
        reloadInFlight = true
        lock.unlock()

        let ready = DispatchSemaphore(value: 0)
        queue.async { [weak self] in
            self?.reloadNow(source: source)
            ready.signal()
        }
        if waitForResult {
            _ = ready.wait(timeout: .now() + 0.3)
        }
    }

    private func reloadNow(source: String) {
        // ⚠️ Підпис знімається ДО читання вмісту. Якщо зробити навпаки і
        // файл перезапишуть між двома викликами, у кеш ляже СТАРИЙ вміст
        // під НОВИМ підписом — і він застрягне там назавжди.
        let signature = readSignature()
        let result = loadEntries()
        apply(loadResult: result, signature: signature, source: source)
        // Лічильник росте ПІСЛЯ застосування: тести чекають саме на нього, і якщо
        // збільшити його раніше, очікування закінчиться до того, як записи ляжуть
        // у кеш (на навантаженій машині тест би блимав).
        lock.lock(); readAttemptCount += 1; lock.unlock()
    }

    /// Застосовує результат ОДНІЄЇ спроби читання.
    ///
    /// Успіх — записи і підпис запам'ятовуються. Помилка читання — попередні записи
    /// лишаються чинними, підпис НЕ запам'ятовується, і позначається час невдачі,
    /// щоб наступна фраза спробувала знову. «Файлу немає» помилкою не
    /// вважається: `loadEntries` повертає для нього порожній успіх, і тоді
    /// користувацьких замін справді немає.
    @discardableResult
    func apply(
        loadResult: Result<[AbbreviationDictionaryEntry], AbbreviationDictionaryError>,
        signature: AbbreviationDictionaryFileSignature,
        source: String
    ) -> AbbreviationDictionaryReloadDecision {
        switch loadResult {
        case .success(let userEntries):
            let merged = AbbreviationDictionary.mergedEntries(userEntries: userEntries)
            lock.lock()
            cachedEntries = merged
            matcher = AbbreviationDictionaryMatcher(entries: merged)
            cachedSignature = signature
            lastFailedReloadAt = nil
            reloadInFlight = false
            lock.unlock()
            NSLog("ABBREV_DICT_DIAG source=%@ bundled=%d user=%d total=%d", source, AbbreviationDictionary.bundledEntries.count, userEntries.count, merged.count)
            return .applied(entryCount: merged.count)
        case .failure(let error):
            lock.lock()
            let keptCount = cachedEntries.count
            lastFailedReloadAt = now()
            reloadInFlight = false
            lock.unlock()
            NSLog("ABBREV_DICT_DIAG source=%@ read-failed=%@ kept=%d signature-not-remembered", source, String(describing: error), keptCount)
            return .keptPreviousAfterReadFailure
        }
    }

    /// Лише для тестів: що зараз лежить у кеші.
    var cachedEntriesForTesting: [AbbreviationDictionaryEntry] {
        lock.lock(); defer { lock.unlock() }
        return cachedEntries
    }

    /// Лише для тестів: який підпис кеш вважає обробленим.
    var cachedSignatureForTesting: AbbreviationDictionaryFileSignature {
        lock.lock(); defer { lock.unlock() }
        return cachedSignature
    }

    private static let notificationCallback: CFNotificationCallback = { _, observer, _, _, _ in
        guard let observer else { return }
        Unmanaged<AbbreviationDictionaryCache>.fromOpaque(observer).takeUnretainedValue().refreshAsync()
    }
}
