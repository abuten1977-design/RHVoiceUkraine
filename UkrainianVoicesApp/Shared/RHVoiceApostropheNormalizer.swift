import Foundation

enum RHVoiceApostropheNormalizer {
    static let engineApostrophe = "\u{0027}"

    static func normalizeStandaloneApostropheRequest(_ ssml: String) -> String? {
        let text = extractTextSegments(from: ssml).joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        return spokenStandaloneApostropheName(for: text)
    }

    /// VoiceOver does not always send the letter «і» itself. When the user moves
    /// character by character it sends the letter's Unicode NAME instead
    /// («білорусько-українська i»), and the trailing letter inside that name is a
    /// LATIN i (U+0069), not the Cyrillic і — measured on an iPhone 12,
    /// iOS 26.6.1, build 226, syslog capture 2026-09-06 (`cap26_2026-09-06.txt`).
    /// A Ukrainian engine reads that Latin letter the English way, which is the
    /// «ай» heard at the end of the phrase.
    ///
    /// Scope was originally ONE letter. Correction of an earlier wrong claim in
    /// this comment (2026-09-07): «ї» does NOT arrive as the
    /// bare letter — the same capture also contains « українська ї » and « yi »
    /// (two LATIN letters).
    ///
    /// Second correction (2026-09-08, same capture `cap26_2026-09-06.txt`):
    /// « українська ї » is what iOS sends when the user reads the letter «є»
    /// by character, not «ї» — iOS names the WRONG letter (Cyrillic ї, U+0457)
    /// in its own Ukrainian VoiceOver localization, so it sounds like «йи»
    /// instead of «йе». That is a bug in iOS's localization table, not ours.
    /// The real «ї» arrives as « yi » (two LATIN letters) and sounds correct,
    /// so it stays untouched. By ear the « yi » form sounds fine.
    ///
    /// Decision (2026-09-07 and 2026-09-08): speak just the letter
    /// itself, the same way the other letters are spoken — not a corrected long
    /// description. Covers «і» and «є».
    ///
    /// Third correction (2026-09-08, live captures from both devices —
    /// `cap_letters_2026-09-08_ios26.txt` and
    /// `cap27_letters_2026-09-08.txt`): iOS 26 sends the letter-name
    /// phrase as ONE text run inside the SSML (single `<lang><prosody>` wrap),
    /// so joining every text run and comparing the joined string against the
    /// dictionary is safe — there is only one run to join. iOS 27 sends the
    /// SAME phrase as THREE separate `<s>` sentences (name, pause, alphabet
    /// word, e.g. `<s><lang>...білорусько-українська i...</lang></s>
    /// <s><break.../></s><s><lang>Іван</lang></s>`). Joining those three runs
    /// produces « білорусько-українська i Іван », which is not a dictionary
    /// key, so the old join-then-compare logic silently failed to fire on
    /// iOS 27 — the bug this rewrite fixes.
    ///
    /// Each text run is now checked against the dictionary on its own:
    /// - Exactly one run, and it matches → return the bare letter, unchanged
    ///   from the original iOS 26 behaviour proved on a real phone.
    /// - Several runs, and at least one matches → return the original SSML
    ///   with ONLY the matching run's text replaced; every tag (`<speak>`,
    ///   `<prosody>`, `<s>`, `<lang>`, `<break>`) and every non-matching run
    ///   (the alphabet word) is left exactly as iOS sent it.
    /// - No run matches → nil, same as before (request continues unmodified).
    ///
    /// Safe by construction either way: only a run whose ENTIRE normalized
    /// text equals a dictionary key is touched, so it cannot collide with
    /// ordinary text that merely contains these words as a substring.
    /// 08.10.2026: «ґ» по літерах має звучати так, щоб її було
    /// чути відмінною від «г». Голос на одиночній «ґ» каже «ґе», а на слух це
    /// майже «ге». Офіційна назва літери — «ґе» (правопис), тому до неї
    /// додано уточнення «тверде». Діє для маленької і великої, iPhone і Mac.
    static let gheSpokenName = "тверде ґе"

    static func normalizeStandaloneLetterNameRequest(_ ssml: String, iosLetterTable: Bool = usesIOSLetterTable) -> String? {
        let segments = extractTextSegments(from: ssml)
        guard !segments.isEmpty else { return nil }

        if let ghe = spokenStandaloneGheLetter(joined: segments.joined()) {
            return ghe
        }

        if segments.count == 1 {
            let text = segments[0].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            return spokenStandaloneLetterName(for: text, iosLetterTable: iosLetterTable)
        }

        let (rewritten, matchedAny) = replacingEachTextSegment(in: ssml) { segment in
            spokenStandaloneLetterName(for: segment, iosLetterTable: iosLetterTable)
        }
        return matchedAny ? rewritten : nil
    }

    /// The real letter «ґ» on its own, or with a capital marker — macOS sends
    /// « прописная <say-as characters>ґ</say-as> », iOS « Велика <say-as>ґ</say-as> ».
    private static func spokenStandaloneGheLetter(joined: String) -> String? {
        let collapsed = joined
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if collapsed == "ґ" || collapsed == "Ґ" { return gheSpokenName }
        for (marker, spokenMarker) in capitalLetterMarkers {
            let lower = collapsed.lowercased()
            if lower == marker + " ґ" { return spokenMarker + " " + gheSpokenName }
        }
        return nil
    }

    /// Walks `ssml` exactly like `extractTextSegments`, but rebuilds the
    /// string: every tag is copied through untouched, and each non-empty text
    /// run is individually offered to `replacement`. A run is substituted only
    /// when `replacement` returns non-nil for THAT run — there is no joining
    /// of runs, so a match in one run cannot be triggered or blocked by the
    /// content of a neighbouring run.
    private static func replacingEachTextSegment(
        in ssml: String,
        replacement: (String) -> String?
    ) -> (result: String, matchedAny: Bool) {
        var output = ""
        var textSegment = ""
        var insideTag = false
        var matchedAny = false

        func flushTextSegment() {
            guard !textSegment.isEmpty else { return }
            if let replaced = replacement(textSegment) {
                output += replaced
                matchedAny = true
            } else {
                output += textSegment
            }
            textSegment.removeAll(keepingCapacity: true)
        }

        for character in ssml {
            if insideTag {
                output.append(character)
                if character == ">" {
                    insideTag = false
                }
            } else if character == "<" {
                flushTextSegment()
                insideTag = true
                output.append(character)
            } else {
                textSegment.append(character)
            }
        }
        flushTextSegment()

        return (output, matchedAny)
    }

    private static func spokenStandaloneLetterName(for text: String, iosLetterTable: Bool) -> String? {
        // Invisible formatting scalars are category Cf, so neither
        // `.whitespacesAndNewlines` nor the regex `\s` removes them — and a live
        // iOS 27 capture did contain U+200E inside a VoiceOver string (see
        // the 2026-09-05 iOS 26/27 button capture, part 2 — iPhone18,3,
        // iOS 27.0; the LRM sits inside the element label at the input-ssml
        // stage). Note it was seen in a button label, not in a letter-name
        // request, so this hardening is defensive, not a reproduced failure.
        // Strip them
        // (and any surrounding punctuation) before comparing, or the rule misses
        // silently.
        let visibleScalars = text.unicodeScalars.filter { !invisibleFormattingScalars.contains($0) }
        let trimSet = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)
        let collapsed = String(String.UnicodeScalarView(visibleScalars))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: trimSet)
            .lowercased()
        if let direct = letterNameReplacement(for: collapsed, iosLetterTable: iosLetterTable) {
            return direct
        }
        return capitalLetterNameReplacement(for: collapsed, iosLetterTable: iosLetterTable)
    }

    /// iOS 27 prefixes the letter description with the word «Велика» when caps
    /// input is on, and an iOS 26 phone whose VoiceOver speaks Russian prefixes
    /// it with «Прописная» (both measured 18.09.2026 — iPhone 17 / iOS 27.2:
    /// « Велика   ghe, піднесення »; iPhone 12 / iOS 26.6.1:
    /// « Прописная гэ с подъемом »). The description itself is unchanged, so the
    /// whole-run equality test missed and the letter was read verbatim.
    /// The marker word is kept — the user must still hear that the letter is
    /// capital — and only the description part is replaced.
    private static func capitalLetterNameReplacement(for collapsed: String, iosLetterTable: Bool) -> String? {
        for (marker, spokenMarker) in capitalLetterMarkers {
            let prefix = marker + " "
            guard collapsed.hasPrefix(prefix) else { continue }
            let rest = String(collapsed.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let letter = letterNameReplacement(for: rest, iosLetterTable: iosLetterTable) else { continue }
            return spokenMarker + " " + letter
        }
        return nil
    }

    /// Lowercased marker → what we put back into the text. Ukrainian «Велика»
    /// comes from the uk table, «Прописная»/«Заглавная» from the ru one.
    private static let capitalLetterMarkers: [(String, String)] = [
        ("велика", "Велика"),
        ("прописная", "Прописная"),
        ("заглавная", "Заглавная")
    ]

    private static let invisibleFormattingScalars: Set<UnicodeScalar> = {
        var scalars = Set<UnicodeScalar>()
        for value: UInt32 in 0x200B...0x200F {
            scalars.insert(UnicodeScalar(value)!)
        }
        scalars.insert(UnicodeScalar(0x2060)!) // word joiner
        scalars.insert(UnicodeScalar(0xFEFF)!) // BOM / zero-width no-break space
        return scalars
    }()

    /// Keys cover what was measured plus the near variants we cannot rule out,
    /// because the wording comes from an iOS localization table we do not own:
    /// both word orders, and both the Latin «i» (measured) and the Cyrillic «і»
    /// (so a device that sends the correct letter is normalized too).
    ///
    /// «є» entries (measured 2026-09-06, `cap26_2026-09-06.txt`): iOS sends
    /// « українська ї » when the user reads «є» by character — it names the
    /// wrong (Cyrillic ї) letter, which is why «є» sounds like «йи». Also cover
    /// « українська є » (the correct wording, in case Apple fixes its own
    /// localization) and both word orders, matching the style already used for
    /// «і» above.
    ///
    /// ⚠ TIED TO A CURRENT APPLE BUG — RECHECK ON EVERY MAJOR iOS RELEASE
    /// (2026-09-08). « українська ї » is the CORRECT Unicode
    /// name of the letter «ї». The key is right today only because Apple's own
    /// `VOTOutputPunctuation` [uk] table currently emits it for «є» instead
    /// (proved in the capture: the phrase is always followed by the alphabet
    /// word «Євген», while the real «ї» arrives as « yi » followed by «Їжак»).
    /// If Apple ever fixes that table, the real «ї» will start arriving as
    /// « українська ї » and this rule would speak «є» for it — the same defect
    /// moved to the neighbouring letter. The « українська є » key does NOT
    /// protect against that. This cannot be disproved by measurement today; it
    /// needs a fresh capture after an iOS upgrade.
    /// «ґ» entries (measured 2026-09-14, `/tmp/cap_g_2026-09-14_0957.txt`,
    /// iPhone 12 / iOS 26.6.1, build 230): reading the SMALL «ґ» by character
    /// sends ` ghe, піднесення ` — the Unicode name of U+0491 half-translated
    /// by Apple, Latin «ghe» plus a Ukrainian word. By ear it sounds exactly so:
    /// «г піднесення». The comma sits INSIDE the string, and the trim below
    /// only strips punctuation at the edges, so the key keeps it; the
    /// comma-less and swapped-order variants are covered for the same reason
    /// as above, plus a Cyrillic «ге» spelling in case Apple finishes the
    /// translation.
    /// ⚠️ The CAPITAL «Ґ» is NOT here on purpose: it arrives correctly, as
    /// «Велика» plus the real letter inside a `say-as` tag, and it was
    /// confirmed by ear that it already sounds right. A key for it would
    /// change something that is not broken.
    private static let commonLetterNameReplacements: [String: String] = [
        "білорусько-українська i": "і",
        "білорусько-українська і": "і",
        "українсько-білоруська i": "і",
        "українсько-білоруська і": "і",
        "українська є": "є",
        "є українська": "є",
        "ghe, піднесення": gheSpokenName,
        "ghe піднесення": gheSpokenName,
        "піднесення, ghe": gheSpokenName,
        "піднесення ghe": gheSpokenName,
        "ге, піднесення": gheSpokenName,
        "ге піднесення": gheSpokenName,
        // Russian VOTOutputPunctuation table — measured 18.09.2026 on
        // iPhone 12 / iOS 26.6.1, where VoiceOver answered from the ru strings
        // (« белорусская и украинская i », « украинская йе », « йи »,
        // « гэ с подъемом »). The Ukrainian voice read those words literally.
        "белорусская и украинская i": "і",
        "белорусская и украинская і": "і",
        "украинская и белорусская i": "і",
        "украинская и белорусская і": "і",
        "украинская йе": "є",
        "йе украинская": "є",
        "йи": "ї",
        "гэ с подъемом": gheSpokenName,
        "гэ с подъёмом": gheSpokenName,
        "гэ, с подъемом": gheSpokenName,
        "гэ, с подъёмом": gheSpokenName,
        // macOS VoiceOver sends the plain ENGLISH Unicode name — measured
        // 08.10.2026 on MacBook Pro / macOS 26.6.2 (system language ru-UA),
        // build 1.0.2, TextEdit, arrow right by character
        // (`copilot/mac_probe_2026-10-08/chars.txt`). Small letters arrive as
        // the bare name; capital «І» as « прописная cyrillic capital letter
        // byelorussian-ukrainian i » (the marker rule above handles the prefix).
        // Capital «Ґ», «Є», «Ї» arrive as the real letter in `say-as` and are
        // not touched. «ї» arrived decomposed: «…i» + «combining diaeresis»
        // glued without a space.
        "cyrillic small letter ghe with upturn": gheSpokenName,
        "cyrillic capital letter ghe with upturn": gheSpokenName,
        "cyrillic small letter ukrainian ie": "є",
        "cyrillic capital letter ukrainian ie": "є",
        "cyrillic small letter byelorussian-ukrainian i": "і",
        "cyrillic capital letter byelorussian-ukrainian i": "і",
        "cyrillic small letter byelorussian-ukrainian icombining diaeresis": "ї",
        "cyrillic small letter byelorussian-ukrainian i combining diaeresis": "ї",
        "cyrillic capital letter byelorussian-ukrainian icombining diaeresis": "ї",
        "cyrillic capital letter byelorussian-ukrainian i combining diaeresis": "ї",
        "cyrillic small letter yi": "ї",
        "cyrillic capital letter yi": "ї"
    ]

    /// « українська ї » — це iOS-форма букви «є» (помилка таблиці Apple, див. вище).
    /// На Маці VoiceOver описує букви англійськими назвами Unicode, тож там рядок
    /// «Українська ї» — звичайний текст, і правило заміняло його буквою «є»
    /// (корпус 2.2, LET-mac-0200, 19.10.2026). Тому ці два ключі — лише для iOS.
    /// Тести ганяються на Маці (симулятор iOS зламаний), тому iOS-таблицю вмикає
    /// параметр, а не лише `#if`: так перевірка iOS-поведінки лишається живою.
    private static let iosOnlyLetterNameReplacements: [String: String] = [
        "українська ї": "є",
        "ї українська": "є"
    ]

    static let usesIOSLetterTable: Bool = {
        #if os(iOS)
        return true
        #else
        return false
        #endif
    }()

    private static func letterNameReplacement(for key: String, iosLetterTable: Bool) -> String? {
        commonLetterNameReplacements[key] ?? (iosLetterTable ? iosOnlyLetterNameReplacements[key] : nil)
    }

    static func normalizeInTextSegments(
        _ ssml: String,
        datesAsWords: Bool = true,
        timeAsWords: Bool = true,
        abbreviationsAsWords: Bool = true,
        abbreviationDictionaryEnabled: Bool = true,
        abbreviationDictionaryEntries: [AbbreviationDictionaryEntry]? = nil,
        phoneProcessing: Bool = true,
        phoneReadingMode: RHVoicePhoneNumberReadingMode = .groups,
        slashFractionsAsWords: Bool = true
    ) -> String {
        let withDates = datesAsWords ? normalizeSplitDateSayAsBlocks(in: ssml) : ssml
        let ssml = phoneProcessing
            ? normalizeTelephoneSayAsBlocks(in: withDates, datesAsWords: datesAsWords, phoneReadingMode: phoneReadingMode)
            : withDates
        var output = ""
        var textSegment = ""
        var tagSegment = ""
        var insideTag = false
        var preserveTelephoneSayAsText = false
        // Текст усередині <say-as> (наприклад, «читати по літерах») не розрізаємо на слова.
        var sayAsDepth = 0

        for character in ssml {
            if insideTag {
                tagSegment.append(character)
                if character == ">" {
                    output += preserveTelephoneSayAsText
                        ? textSegment
                        : normalizeTextSegment(textSegment, datesAsWords: datesAsWords, timeAsWords: timeAsWords, abbreviationsAsWords: abbreviationsAsWords, abbreviationDictionaryEnabled: abbreviationDictionaryEnabled, abbreviationDictionaryEntries: abbreviationDictionaryEntries, phoneProcessing: phoneProcessing, phoneReadingMode: phoneReadingMode, slashFractionsAsWords: slashFractionsAsWords, splitCamelCase: sayAsDepth == 0)
                    textSegment.removeAll(keepingCapacity: true)
                    output += tagSegment
                    if isClosingSayAsTag(tagSegment) {
                        sayAsDepth = max(0, sayAsDepth - 1)
                    } else if isOpeningSayAsTag(tagSegment) {
                        sayAsDepth += 1
                    }
                    if !phoneProcessing {
                        if isClosingTelephoneSayAsTag(tagSegment) {
                            preserveTelephoneSayAsText = false
                        } else if isOpeningTelephoneSayAsTag(tagSegment) {
                            preserveTelephoneSayAsText = true
                        }
                    }
                    tagSegment.removeAll(keepingCapacity: true)
                    insideTag = false
                }
            } else if character == "<" {
                insideTag = true
                tagSegment.append(character)
            } else {
                textSegment.append(character)
            }
        }

        if insideTag {
            output += (preserveTelephoneSayAsText
                ? textSegment
                : normalizeTextSegment(textSegment, datesAsWords: datesAsWords, timeAsWords: timeAsWords, abbreviationsAsWords: abbreviationsAsWords, abbreviationDictionaryEnabled: abbreviationDictionaryEnabled, abbreviationDictionaryEntries: abbreviationDictionaryEntries, phoneProcessing: phoneProcessing, phoneReadingMode: phoneReadingMode, slashFractionsAsWords: slashFractionsAsWords, splitCamelCase: sayAsDepth == 0)) + tagSegment
        } else {
            output += preserveTelephoneSayAsText
                ? textSegment
                : normalizeTextSegment(textSegment, datesAsWords: datesAsWords, timeAsWords: timeAsWords, abbreviationsAsWords: abbreviationsAsWords, abbreviationDictionaryEnabled: abbreviationDictionaryEnabled, abbreviationDictionaryEntries: abbreviationDictionaryEntries, phoneProcessing: phoneProcessing, phoneReadingMode: phoneReadingMode, slashFractionsAsWords: slashFractionsAsWords, splitCamelCase: sayAsDepth == 0)
        }
        return output
    }

    private static func isOpeningSayAsTag(_ tag: String) -> Bool {
        tag.range(of: #"^<say-as\b[^>]*(?<!/)>$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func isClosingSayAsTag(_ tag: String) -> Bool {
        tag.range(of: #"^</say-as\s*>$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func isOpeningTelephoneSayAsTag(_ tag: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: #"^<say-as\b(?=[^>]*\binterpret-as\s*=\s*["']telephone["'])[^>]*>$"#, options: [.caseInsensitive]) else { return false }
        return regex.firstMatch(in: tag, range: NSRange(tag.startIndex..<tag.endIndex, in: tag)) != nil
    }

    private static func isClosingTelephoneSayAsTag(_ tag: String) -> Bool {
        tag.range(of: #"^</say-as\s*>$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func normalizeText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&apos;", with: engineApostrophe)
            .replacingOccurrences(of: "&#39;", with: engineApostrophe)
            .replacingOccurrences(of: "&#x27;", with: engineApostrophe)
            .replacingOccurrences(of: "&#X27;", with: engineApostrophe)
            .replacingOccurrences(of: "&#96;", with: engineApostrophe)
            .replacingOccurrences(of: "&#x60;", with: engineApostrophe)
            .replacingOccurrences(of: "&#X60;", with: engineApostrophe)
            .replacingOccurrences(of: "&grave;", with: engineApostrophe)
            .replacingOccurrences(of: "\u{0027}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{2019}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{2018}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{2032}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{02BC}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{00B4}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{FF07}", with: engineApostrophe)
            .replacingOccurrences(of: "\u{0060}", with: engineApostrophe)
            // М'який перенос U+00AD — невидима позначка «тут можна перенести».
            // Рушій бачив у ньому межу слова: «пере­вірка» → «пере вірка» (корпус 2.2).
            .replacingOccurrences(of: "\u{00AD}", with: "")
    }

    private static func normalizeTextSegment(
        _ text: String,
        datesAsWords: Bool = true,
        timeAsWords: Bool = true,
        abbreviationsAsWords: Bool = true,
        abbreviationDictionaryEnabled: Bool = true,
        abbreviationDictionaryEntries: [AbbreviationDictionaryEntry]? = nil,
        phoneProcessing: Bool = true,
        phoneReadingMode: RHVoicePhoneNumberReadingMode = .groups,
        slashFractionsAsWords: Bool = true,
        splitCamelCase: Bool = true
    ) -> String {
        // ⭐Замір 29.09.2026 (iPhone 12, iOS 26.6.1): частину знаків VoiceOver
        // переписує СВОЇМИ словами ще до нас, і наші правила шукають запис,
        // якого вже немає. Тому найперший крок — повернути вихідний вигляд.
        let withSpokenForms = normalizeVoiceOverSpokenForms(
            in: normalizeText(text),
            abbreviationsAsWords: abbreviationsAsWords
        )
        let withDates = datesAsWords ? normalizeDates(in: withSpokenForms) : withSpokenForms
        // Час має бути розібраний ДО normalizeNumbers, інакше «17» і «01»
        // з «17:01» будуть з'їдені як окремі числа ще до того, як ми
        // побачимо двокрапку між ними.
        // «Масштаб 1:20», «Співвідношення 16:9» — двокрапка тут не час (корпус 2.2).
        // Іде ДО правила часу, інакше «1:20» стало б «перша година двадцять хвилин».
        let withScales = normalizeOrdinalSuffixes(in: normalizeScaleRatios(in: withDates))
        let withTime = timeAsWords ? normalizeTime(in: withScales) : withScales
        // «Нотатки» автозаміною перетворюють «1/2» на символ «½» — рушій його
        // мовчки пропускає (аудит доступності, збірка 206).
        let withVulgarFractions = normalizeVulgarFractions(in: withTime)
        let withTimeUnits = abbreviationsAsWords ? normalizeTimeUnitAbbreviations(in: withVulgarFractions) : withVulgarFractions
        let withAbbreviations = abbreviationsAsWords ? normalizeMeasurementUnits(in: withTimeUnits) : withTimeUnits
        // «грн» мусить узгодитись із числом ДО словника замін (нижче), бо там
        // заміна пласка і завжди дає «гривні» (борг 30.09.2026).
        let withCurrency = abbreviationsAsWords ? normalizeCurrencyAbbreviations(in: withAbbreviations) : withAbbreviations
        let withOblast = abbreviationsAsWords ? normalizeOblastAbbreviation(in: withCurrency) : withCurrency
        let withPercent = normalizePercentSigns(in: withOblast)
        // First replace genuine phones. The phone pass uses the shared
        // classifier, so `+9 000.00` remains available for the money pass.
        let withPhones = phoneProcessing ? normalizePhones(in: withPercent, readingMode: phoneReadingMode) : withPercent
        // Арифметичні знаки — ПІСЛЯ телефонів (там «+» — частина номера) і ДО
        // сум, щоб «-17 000» дійшло до грошового правила вже словом «мінус».
        let withSigns = normalizeArithmeticSigns(in: withPhones)
        // «30 118 крапка 90»: iOS проговорює крапку словом у сумах так само,
        // як у датах — ДО грошового правила, поки цифри ще не стали словами.
        let withVerbalizedDecimals = normalizeVerbalizedDotDecimals(in: withSigns)
        // Bank apps frequently provide balances as ordinary text rather than
        // a telephone say-as block.
        let withGroupedAmounts = normalizeGroupedAmounts(in: withVerbalizedDecimals)
        let withNumbers = normalizeNumbers(in: withGroupedAmounts, slashFractionsAsWords: slashFractionsAsWords)
        // «USB3», «LTE2» → «USB 3»: між великими літерами і цифрою немає межі слова,
        // і ні словник, ні правило абревіатур такий запис не бачили (корпус 2.2).
        let withSplitLetterDigits = replacingMatches(
            in: withNumbers,
            pattern: #"(?<![\p{L}\p{N}])([A-Z]{2,4})([0-9]{1,3})(?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let letters = Range(match.range(at: 1), in: source),
                  let digits = Range(match.range(at: 2), in: source),
                  // «XC90», «LV1» — назви моделей; римські літери далі стали б числом.
                  !isPureRomanNumeralToken(String(source[letters])) else { return nil }
            return "\(source[letters]) \(source[digits])"
        }
        let dictionary: ((String) -> String)? = abbreviationDictionaryEnabled
            ? { normalizeAbbreviationDictionary(in: $0, entries: abbreviationDictionaryEntries) }
            : nil
        let withDictionary = dictionary?(withSplitLetterDigits) ?? withSplitLetterDigits
        // Після словника (там «WiFi» і власні записи користувача) і до правила
        // абревіатур: хвіст «GPT» у «ChatGPT» має дійти до нього окремим словом.
        // Частини розрізаного слова ще раз проходять словник («FaceID» → «Face» + запис «ID»).
        let withCamelCaseSplit = splitCamelCase
            ? splitCamelCaseLatinWords(in: withDictionary, dictionary: dictionary)
            : withDictionary
        return normalizeLatinAbbreviations(in: withCamelCaseSplit)
    }

    /// 08.12.2026: «iMessage» → «i Message», «AppleVis» → «Apple Vis».
    /// Рушій 1.16.4 (і наш, і в NVDA) переводить слово в малі літери ДО англійського
    /// розбору, межа на великій літері губиться, і незнайоме ціле слово англійський
    /// модуль вгадує погано («імеадж», «ельвіс»). Розрізані частини він знає.
    /// Не ріжемо: перед однією останньою великою літерою («DeepL», «PhD»), слова на «OS»
    /// (окремо рушій читає «ас»), одиниці й формули, де жодна частина не довша двох літер
    /// («kPa», «mmHg», «NaCl»), «Mc…», текст усередині <say-as>, а також адреси,
    /// пошту і шляхи (сусідні «.», «/», «@», «_», «\»).
    private static let camelCaseExcludedTokens: Set<String> = [
        "mAh", "kHz", "MHz", "GHz", "THz", "kWh", "MWh", "GWh", "mWh", "kW", "MW", "mW", "dB", "dBm", "kB", "MB", "GB", "TB", "KiB", "MiB", "GiB"
    ]

    private static func splitCamelCaseLatinWords(in text: String, dictionary: ((String) -> String)?) -> String {
        replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}_./@\\:#-])([A-Za-z]*[a-z][A-Z][A-Za-z]*)(?![\p{L}\p{N}_/@\\])(?!\.[\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range(at: 1), in: source) else { return nil }
            let token = String(source[range])
            // «iPadOS» цілим рушій читає «айпейдоуз», розрізаним — гірше («ай падоуз»).
            guard !camelCaseExcludedTokens.contains(token), !token.hasPrefix("Mc"), !token.hasSuffix("OS") else { return nil }
            let parts = camelCaseParts(of: token)
            guard parts.count > 1, parts.contains(where: { $0.count >= 3 }) else { return nil }
            let split = parts.joined(separator: " ")
            return dictionary?(split) ?? split
        }
    }

    private static func camelCaseParts(of token: String) -> [String] {
        let chars = Array(token)
        var parts: [String] = []
        var current = ""
        for index in chars.indices {
            let char = chars[index]
            if index > 0, char.isUppercase {
                let previous = chars[index - 1]
                let nextIsLower = index + 1 < chars.count && chars[index + 1].isLowercase
                // Межа перед великою: після малої, або всередині ряду великих перед «Xx».
                let boundary = previous.isLowercase || (previous.isUppercase && nextIsLower)
                if boundary {
                    let tail = String(chars[index...])
                    let tailIsAllUpper = tail.allSatisfy { $0.isUppercase }
                    // Одна велика в кінці («DeepL») — лишаємо злитно.
                    let keepGlued = tailIsAllUpper && tail.count == 1
                    if !keepGlued {
                        parts.append(current)
                        current = ""
                    }
                }
            }
            current.append(char)
        }
        parts.append(current)
        return parts
    }

    /// Dictionary substitutions are deliberately last among structured values:
    /// dates, time, phones and amounts have already consumed their tokens.
    private static func normalizeAbbreviationDictionary(in text: String, entries: [AbbreviationDictionaryEntry]?) -> String {
        let replace: (String, (String, Range<String.Index>, String) -> Bool) -> String
        if let entries {
            let matcher = AbbreviationDictionaryMatcher(entries: entries)
            replace = { value, guardReplacement in matcher.replace(in: value, shouldReplace: guardReplacement) }
        } else {
            replace = { value, guardReplacement in AbbreviationDictionaryCache.shared.replace(in: value, shouldReplace: guardReplacement) }
        }
        return replace(text) { key, range, source in
            !isProtectedTextualDateToken(key, source: source, range: range)
        }
    }

    /// When date reading is deliberately disabled, retain the original date
    /// tokens rather than letting the independent dictionary partially rewrite
    /// an invalid or short textual date (for example `чт 23 лип.`).
    private static func isProtectedTextualDateToken(_ key: String, source: String, range: Range<String.Index>) -> Bool {
        let normalized = key.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let before = String(source[..<range.lowerBound])
        let after = String(source[range.upperBound...])
        let weekdays: Set<String> = ["пн", "вт", "ср", "чт", "пт", "сб", "нд"]
        let months: Set<String> = ["січ", "лют", "бер", "квіт", "трав", "черв", "лип", "серп", "вер", "жовт", "лист", "груд"]
        if weekdays.contains(normalized) {
            return after.range(of: #"^\.?,?\s*[0-9]{1,2}(?:[.\s]|$)"#, options: .regularExpression) != nil
        }
        if months.contains(normalized) {
            if before.range(of: #"[0-9]{1,2}\s*$"#, options: .regularExpression) != nil
                || after.range(of: #"^\s*[0-9]{4}\b"#, options: .regularExpression) != nil {
                return true
            }
            // 19.10.2026 (корпус 2.2): шість скорочень самі є словами — «лист», «трав»,
            // «лип», «серп», «груд», «січ». У КІНЦІ речення («написав тобі лист.»,
            // «багато трав.») це слово, а не місяць. Посеред речення («Перші дні лист.
            // морозні») і після «кінець / початок / середина» («в кінці лип.») — місяць.
            // Решта скорочень («бер.», «жовт.») словами не бувають і розгортаються завжди.
            let wordLike: Set<String> = ["лист", "трав", "лип", "серп", "груд", "січ"]
            guard wordLike.contains(normalized), key.hasSuffix(".") else { return false }
            let atSentenceEnd = after.range(of: #"^\s*($|[\p{Lu}!?…])"#, options: .regularExpression) != nil
            guard atSentenceEnd else { return false }
            let monthContext = before.range(
                of: #"(?i)(?<![\p{L}])(кінець|кінця|кінці|початок|початку|середина|середини|середині|половина|половини)\s+$"#,
                options: .regularExpression
            ) != nil
            return !monthContext
        }
        // «50 кв. м» — квадратні метри, а не «квартира м». Неоднозначне — не чіпаємо.
        if normalized == "кв" {
            return after.range(of: #"^\s*м(?:²|2)?(?![\p{L}\p{N}])"#, options: .regularExpression) != nil
        }
        return false
    }

    private static func spokenStandaloneApostropheName(for text: String) -> String? {
        switch text {
        case "'", "&apos;", "&#39;", "&#x27;", "&#X27;":
            return "прямий апостроф"
        case "\u{2019}":
            return "правий апостроф"
        case "\u{2018}":
            return "лівий апостроф"
        case "\u{02BC}":
            // 08.10.2026: український апостроф — найчастіший
            // знак, тож просто «апостроф»; решта видів лишаються з уточненням.
            return "апостроф"
        case "\u{0060}", "&#96;", "&#x60;", "&#X60;", "&grave;":
            return "зворотний апостроф"
        case "\u{2032}":
            return "штрих"
        case "\u{00B4}":
            return "акут"
        case "\u{FF07}":
            return "повноширинний апостроф"
        default:
            return macEnglishApostropheNames[text.lowercased()]
        }
    }

    /// macOS VoiceOver reading by character sends the ENGLISH Unicode name of
    /// the mark instead of the mark itself — measured 08.10.2026 on
    /// MacBook Pro / macOS 26.6.2, build 1.0.2: « modifier letter apostrophe »
    /// for U+02BC (the Ukrainian keyboard apostrophe). The other names are the
    /// official Unicode names of the marks above, mapped to the same words.
    private static let macEnglishApostropheNames: [String: String] = [
        "modifier letter apostrophe": "апостроф",
        "apostrophe": "прямий апостроф",
        "right single quotation mark": "правий апостроф",
        "left single quotation mark": "лівий апостроф",
        "grave accent": "зворотний апостроф",
        "prime": "штрих",
        "acute accent": "акут",
        "fullwidth apostrophe": "повноширинний апостроф"
    ]

    /// Те, що VoiceOver вимовив за нас (доведено заміром 29.09.2026, журнал
    /// `cap26_2026-09-29_контрольний_текст.txt`, рядки від `vot`):
    ///
    /// * `1/2` при увімкненій пунктуації доходить як «1 скісна риска 2» —
    ///   самого знака в тексті вже немає, і правило дробів мовчить;
    /// * `45 хв.` доходить як «45 Хвылын» — VoiceOver розгорнув скорочення сам,
    ///   ще й російськими літерами. Такого слова в українській мові немає,
    ///   тому переплутати його зі звичайним текстом неможливо.
    ///
    /// Ми повертаємо ВИХІДНИЙ запис, а не пишемо окремі правила для усної
    /// форми. Інакше та сама логіка (нуль попереду — дата, дві риски — не дріб,
    /// відмінювання хвилин, вимикач дробів) жила б у двох місцях і розійшлася б.
    private static func normalizeVoiceOverSpokenForms(
        in text: String,
        abbreviationsAsWords: Bool
    ) -> String {
        // Косу риску повертаємо ТІЛЬКИ між цифрами: у звичайному тексті
        // «скісна риска» може бути просто словами. Вимога цифри з обох боків
        // заразом відсікає «зворотна скісна риска» (це «\», а не дріб) —
        // між цифрою і словом «скісна» там стоїть ще одне слово.
        // Самі цифри навмисно НЕ захоплюємо: інакше в «12 скісна риска 3
        // скісна риска 4» друга риска лишилась би словом, і запис із двома
        // рисками перестав би бути видимим для захисту «дві риски — не дріб».
        let withSlashes = replacingMatches(
            in: text,
            pattern: #"(?<=[0-9])[[:space:]]+скісна[[:space:]]+риска[[:space:]]+(?=[0-9])"#,
            options: [.caseInsensitive]
        ) { _, _ in "/" }

        // Замірено лише форму «Хвылын»; закінчення додано на запас, бо слова
        // з таким коренем в українській мові немає — зіпсувати нічого не може.
        // Поруч із числом віддаємо роботу старому правилу скорочень: воно
        // єдине знає відмінювання («одна хвилина», «дві хвилини», «п'ять хвилин»).
        // Скорочення вимкнені — розгортати нема кому, пишемо слово правильно.
        let minutesNextToNumber = replacingMatches(
            in: withSlashes,
            pattern: #"(?<=[0-9])([[:space:]]+)хвылын[ауиыі]?(?![\p{L}\p{N}])"#,
            options: [.caseInsensitive]
        ) { match, source in
            guard let spaceRange = Range(match.range(at: 1), in: source) else { return nil }
            return "\(source[spaceRange])\(abbreviationsAsWords ? "хв" : "хвилин")"
        }

        // Без числа поруч розгортати нема чого — лишається виправити написання.
        return replacingMatches(
            in: minutesNextToNumber,
            pattern: #"(?<![\p{L}\p{N}])хвылын[ауиыі]?(?![\p{L}\p{N}])"#,
            options: [.caseInsensitive]
        ) { _, _ in "хвилин" }
    }

    private static func normalizeNumbers(in text: String, slashFractionsAsWords: Bool = true) -> String {
        let withMixedFractions = replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}/])([0-9]{1,12})\s+цілих\s+([0-9]{1,3})/([0-9]{1,3})(?![\p{L}\p{N}/])"#
        ) { match in
            guard
                let integerRange = Range(match.range(at: 1), in: text),
                let numeratorRange = Range(match.range(at: 2), in: text),
                let denominatorRange = Range(match.range(at: 3), in: text),
                let integerValue = Int(String(text[integerRange])),
                let numerator = Int(String(text[numeratorRange])),
                let denominator = Int(String(text[denominatorRange])),
                let fractionWords = simpleFractionToWords(numerator: numerator, denominator: denominator)
            else { return nil }

            let integerWords = integerToWords(integerValue, feminineLastGroup: true)
            let wholePartName = nounForm(for: integerValue, one: "ціла", few: "цілих", many: "цілих")
            return "\(integerWords) \(wholePartName) \(fractionWords)"
        }

        let withSimpleFractions = replacingMatches(
            in: withMixedFractions,
            pattern: #"(?<![\p{L}\p{N}/])([0-9]{1,12})/([0-9]{1,12})(?![\p{L}\p{N}/])"#
        ) { match in
            guard
                let numeratorRange = Range(match.range(at: 1), in: withMixedFractions),
                let denominatorRange = Range(match.range(at: 2), in: withMixedFractions)
            else { return nil }

            let numeratorText = String(withMixedFractions[numeratorRange])
            let denominatorText = String(withMixedFractions[denominatorRange])

            // Рішення 28.09.2026: НУЛЬ ПОПЕРЕДУ — це не дріб.
            // Дріб так не пишуть, а дата пишеться постійно: 03/11, 3/04, 01/12.
            // Ознака однозначна, тому запис лишаємо як є.
            if hasLeadingZero(numeratorText) || hasLeadingZero(denominatorText) {
                return nil
            }

            guard
                let numerator = Int(numeratorText),
                let denominator = Int(denominatorText)
            else { return nil }

            // Увімкнено — читаємо назвою дробу: «1/2» -> «одна друга».
            // Готовий механізм уже був, ним користувалися лише мішані дроби.
            // Знаменник від 100 механізм не знає — тоді лишаємо старе «дріб».
            if slashFractionsAsWords,
               let fractionWords = simpleFractionToWords(numerator: numerator, denominator: denominator) {
                return fractionWords
            }
            return "\(integerToWords(numerator)) дріб \(integerToWords(denominator))"
        }

        let withDecimals = replacingMatches(
            in: withSimpleFractions,
            pattern: #"(?<![\p{L}\p{N}])([0-9]{1,12}),([0-9]{1,12})(?![\p{L}\p{N}])"#
        ) { match in
            guard
                let integerRange = Range(match.range(at: 1), in: withSimpleFractions),
                let fractionRange = Range(match.range(at: 2), in: withSimpleFractions),
                let integerValue = Int(String(withSimpleFractions[integerRange]))
            else { return nil }

            let fractionDigits = String(withSimpleFractions[fractionRange])
            guard let fractionValue = Int(fractionDigits), fractionValue != 0 else { return nil }

            let integerWords = integerToWords(integerValue, feminineLastGroup: true)
            let wholePartName = nounForm(for: integerValue, one: "ціла", few: "цілих", many: "цілих")
            let fractionWords = integerToWords(fractionValue, feminineLastGroup: true)
            let denominator = fractionalDenominatorName(digitCount: fractionDigits.count, value: fractionValue)

            return "\(integerWords) \(wholePartName) \(fractionWords) \(denominator)"
        }

        return replacingMatches(
            in: withDecimals,
            pattern: #"(?<![\p{L}\p{N}.,])([0-9]{5,12})(?![\p{L}\p{N}.,])"#
        ) { match in
            guard
                let range = Range(match.range(at: 1), in: withDecimals),
                let value = Int(String(withDecimals[range]))
            else { return nil }
            // «Індекс 01001», «Код 00123»: нуль попереду — це код, а не кількість.
            // Ціле число з'їдало нулі («одна тисяча один»); лишаємо цифри рушію,
            // він читає такий запис по цифрах (корпус 2.2, 19.10.2026).
            if hasLeadingZero(String(withDecimals[range])) { return nil }

            return integerToWords(value)
        }
    }

    // Скорочення днів тижня, які трапляються приклеєними до дат:
    // «Нд19.07.2026», «пт, 17.07.2026», «пт 17.07.2026», «пт17.07.2026».
    private static let weekdayNames: [String: String] = [
        "пн": "понеділок",
        "вт": "вівторок",
        "ср": "середа",
        "чт": "четвер",
        "пт": "п'ятниця",
        "сб": "субота",
        "нд": "неділя"
    ]

    // Скорочення місяців з екрана блокування iOS 26 («чт 23 лип.») → повна
    // назва в родовому відмінку. Значення словника — і є повні назви, тож
    // ними ж перевіряємо «вже повну» назву місяця (родовий відмінок).
    private static let monthAbbreviations: [String: String] = [
        "січ": "січня",
        "лют": "лютого",
        "бер": "березня",
        "квіт": "квітня",
        "трав": "травня",
        "черв": "червня",
        "лип": "липня",
        "серп": "серпня",
        "вер": "вересня",
        "жовт": "жовтня",
        "лист": "листопада",
        "груд": "грудня"
    ]

    private static let monthTokenAlternation = #"(?:січ|лют|бер|квіт|трав|черв|лип|серп|вер|жовт|лист|груд|січня|лютого|березня|квітня|травня|червня|липня|серпня|вересня|жовтня|листопада|грудня)"#

    private static func monthGenitiveName(_ token: String) -> String? {
        let lower = token.lowercased()
        if let full = monthAbbreviations[lower] { return full }
        if monthAbbreviations.values.contains(lower) { return lower }
        return nil
    }

    private static func normalizeDates(in text: String) -> String {
        // iOS 26 VoiceOver віддає дати з ОЗВУЧЕНИМИ крапками: «10 крапка 07 крапка 2026»
        // (крапки замінені словом ще ДО синтезатора — доведено логом пристрою 2026-07-21).
        // Розпізнаємо цю форму першою; валідність перевіряє dateToWords, тож
        // «32 крапка 07 крапка 2026» лишається числами, а «1 крапка 16.4» не
        // збігається взагалі (потрібні ДВІ «крапки» між числами).
        let weekdayPrefix = #"(?:(пн|вт|ср|чт|пт|сб|нд)\.?,?\s*)?"#

        // 08.10.2026: слово «року» / «р.» одразу після року правило ЗАБИРАЄ
        // разом із роком — воно саме дописує «року», інакше виходило
        // «… шостого року року» (замір на Маці, `mac_probe_2026-10-08`).
        // 19.10.2026 (корпус 2.2): «2026-10-08» — так дату пишуть програми на Маці
        // (рік-місяць-день). Читаємо як звичайну дату; невалідна лишається цифрами.
        // Замір 08.09.2026 (повідомлення в месенджері, iOS 26/27): VoiceOver віддає
        // «6вересня р.о21:23» — число злипле з місяцем, а «р.» стоїть БЕЗ року.
        // Звучало «шість вересня р». Рішення Андрія 28.11.2026: «шосте вересня»,
        // «р.» без року не вимовляти. Лише повна назва місяця в родовому відмінку.
        let withUngluedMonths = replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}.,])([0-9]{1,2})\s*(січня|лютого|березня|квітня|травня|червня|липня|серпня|вересня|жовтня|листопада|грудня)(?![\p{L}])(\s*р\.)?"#,
            options: [.caseInsensitive]
        ) { match, source in
            guard
                let dayRange = Range(match.range(at: 1), in: source),
                let monthRange = Range(match.range(at: 2), in: source)
            else { return nil }
            let droppedYearMark = match.range(at: 3).location != NSNotFound
            // Без «р.» і з пробілом — нічого не міняємо, далі працює звичайне правило.
            if !droppedYearMark,
               let whole = Range(match.range, in: source),
               source[whole].contains(" ") {
                return nil
            }
            return "\(source[dayRange]) \(source[monthRange])\(droppedYearMark ? " " : "")"
        }

        let withIsoDates = replacingMatches(
            in: withUngluedMonths,
            pattern: #"(?<![\p{L}\p{N}.,\-_])([1-2][0-9]{3})-([0-9]{2})-([0-9]{2})(?![\p{L}\p{N}_]|-[0-9]|\.[A-Za-z])"#,
            options: []
        ) { match, source in
            guard
                let yearRange = Range(match.range(at: 1), in: source),
                let monthRange = Range(match.range(at: 2), in: source),
                let dayRange = Range(match.range(at: 3), in: source),
                let year = Int(String(source[yearRange])),
                let month = Int(String(source[monthRange])),
                let day = Int(String(source[dayRange]))
            else { return nil }
            return dateToWords(day: day, month: month, year: year)
        }

        let withVerbalizedDots = replacingMatches(
            in: withIsoDates,
            pattern: #"(?<![\p{L}\p{N}.,])"# + weekdayPrefix + #"([0-9]{1,2})\s+крапка\s+([0-9]{1,2})\s+крапка\s+([1-2][0-9]{3})(?:\s+(?:року|р\.))?(?![\p{L}\p{N}]|[.,][0-9])"#,
            options: [.caseInsensitive]
        ) { match, source in
            weekdayDateMatchToWords(match, in: source)
        }

        let withDottedDates = replacingMatches(
            in: withVerbalizedDots,
            pattern: #"(?<![\p{L}\p{N}.,])"# + weekdayPrefix + #"([0-9]{1,2})\.([0-9]{1,2})\.([1-2][0-9]{3})(?:\s+(?:року|р\.))?(?![\p{L}\p{N}]|[.,][0-9])"#,
            options: [.caseInsensitive]
        ) { match, source in
            weekdayDateMatchToWords(match, in: source)
        }

        // Екран блокування: «чт 23 лип.», «23 лип.», «чт, 23 лип.», «23 лип. 2026».
        // Рік опційний; місяць — скорочення (з опційною крапкою) або повна назва
        // в родовому відмінку.
        return replacingMatches(
            in: withDottedDates,
            pattern: #"(?<![\p{L}\p{N}.,])"# + weekdayPrefix + #"([0-9]{1,2})\s+("# + monthTokenAlternation + #")\.?(?![\p{L}])(?:\s+([1-2][0-9]{3})(?:\s+(?:року|р\.))?)?(?![\p{L}\p{N}])"#,
            options: [.caseInsensitive]
        ) { match, source in
            // «вул. 8 Березня» — назва вулиці на честь дати: «вулиця Восьмого
            // Березня», а не «восьме березня» (корпус 2.2, 19.10.2026).
            if match.range(at: 1).location == NSNotFound,
               match.range(at: 4).location == NSNotFound,
               let whole = Range(match.range, in: source),
               source[..<whole.lowerBound].range(
                   of: #"(?i)(?<![\p{L}])(вул\.|вулиц\p{L}*|просп\.|проспект\p{L}*|пров\.|провул\p{L}*)\s*$"#,
                   options: .regularExpression
               ) != nil,
               let dayRange = Range(match.range(at: 2), in: source),
               let monthRange = Range(match.range(at: 3), in: source),
               let day = Int(String(source[dayRange])),
               (1...31).contains(day),
               let dayWords = underThousandOrdinalGenitive(day),
               let monthGenitive = monthGenitiveName(String(source[monthRange])) {
                return "\(dayWords) \(monthGenitive)"
            }
            return weekdayMonthAbbrevDateMatchToWords(match, in: source)
        }
    }

    private static func weekdayDateMatchToWords(_ match: NSTextCheckingResult, in text: String) -> String? {
        guard
            let dayRange = Range(match.range(at: 2), in: text),
            let monthRange = Range(match.range(at: 3), in: text),
            let yearRange = Range(match.range(at: 4), in: text),
            let day = Int(String(text[dayRange])),
            let month = Int(String(text[monthRange])),
            let year = Int(String(text[yearRange])),
            let dateWords = dateToWords(day: day, month: month, year: year)
        else { return nil }

        if match.range(at: 1).location != NSNotFound,
           let weekdayRange = Range(match.range(at: 1), in: text),
           let weekdayName = weekdayNames[String(text[weekdayRange]).lowercased()] {
            return "\(weekdayName), \(dateWords)"
        }
        return dateWords
    }

    private static func weekdayMonthAbbrevDateMatchToWords(_ match: NSTextCheckingResult, in text: String) -> String? {
        guard
            let dayRange = Range(match.range(at: 2), in: text),
            let monthRange = Range(match.range(at: 3), in: text),
            let day = Int(String(text[dayRange])),
            (1...31).contains(day),
            let dayWords = dayOrdinalNeuter(day),
            let monthGenitive = monthGenitiveName(String(text[monthRange]))
        else { return nil }

        var result = "\(dayWords) \(monthGenitive)"

        if match.range(at: 4).location != NSNotFound,
           let yearRange = Range(match.range(at: 4), in: text),
           let year = Int(String(text[yearRange])),
           let yearWords = yearOrdinalGenitive(year) {
            result += " \(yearWords) року"
        }

        if match.range(at: 1).location != NSNotFound,
           let weekdayRange = Range(match.range(at: 1), in: text),
           let weekdayName = weekdayNames[String(text[weekdayRange]).lowercased()] {
            return "\(weekdayName), \(result)"
        }
        return result
    }

    /// Юнікодні дробові символи («½»), які «Нотатки» підставляють автозаміною.
    /// Після цифри — змішане число: «1½» → «1 і одна друга».
    private static let vulgarFractionWords: [(String, String)] = [
        ("½", "одна друга"), ("⅓", "одна третя"), ("¼", "одна четверта"),
        ("⅕", "одна п'ята"), ("⅙", "одна шоста"), ("⅐", "одна сьома"),
        ("⅛", "одна восьма"), ("⅑", "одна дев'ята"), ("⅒", "одна десята"),
        ("⅔", "дві третіх"), ("⅖", "дві п'ятих"), ("¾", "три четвертих"),
        ("⅗", "три п'ятих"), ("⅜", "три восьмих"), ("⅘", "чотири п'ятих"),
        ("⅚", "п'ять шостих"), ("⅝", "п'ять восьмих"), ("⅞", "сім восьмих")
    ]

    private static func normalizeVulgarFractions(in text: String) -> String {
        guard text.contains(where: { "½⅓¼⅕⅙⅐⅛⅑⅒⅔⅖¾⅗⅜⅘⅚⅝⅞".contains($0) }) else { return text }
        var result = text
        for (symbol, words) in vulgarFractionWords {
            result = replacingMatches(in: result, pattern: #"([0-9])\s*"# + symbol) { match in
                guard let digitRange = Range(match.range(at: 1), in: result) else { return nil }
                return "\(result[digitRange]) і \(words)"
            }
            result = result.replacingOccurrences(of: symbol, with: words)
        }
        return result
    }

    /// «15%» → «15 відсотків»: рушій цифри читає сам, нам досить правильної
    /// форми іменника. Дробовий відсоток («2,5%») — родовий відмінок.
    private static func normalizePercentSigns(in text: String) -> String {
        replacingMatches(
            in: text,
            // iOS при увiмкненiй пунктуацiї замiнює «%» словом «вiдсоток» — ЗАВЖДИ
            // в однинi, незалежно вiд числа (замiр 24.08.2026). Тому ловимо обидвi
            // форми: сам знак і слово. Слово не видаляємо — лише ставимо у вiрному
            // вiдмiнку, щоб не вiдбирати в користувача те, що вiн сам увiмкнув.
            // Негативний перегляд захищає «вiдсотковий», «вiдсоткова» тощо.
            pattern: #"([0-9]+(?:[.,][0-9]+)?)\s*(?:%|відсоток(?![а-яіїєґА-ЯІЇЄҐ]))"#
        ) { match in
            guard let numberRange = Range(match.range(at: 1), in: text) else { return nil }
            let number = String(text[numberRange])
            if number.contains(",") || number.contains(".") {
                return "\(number) відсотка"
            }
            guard let value = Int(number) else { return nil }
            return "\(number) \(nounForm(for: value, one: "відсоток", few: "відсотки", many: "відсотків"))"
        }
    }

    /// Одиночні «+» і «−» поруч із числом (аудит доступності, збірка 206).
    /// Телефони оброблені раніше, тож «+» тут — арифметичний. Знак мусить
    /// ПРИЛЯГАТИ до цифри: «Ціна — 250 грн», «10 - 15» і маркер списку
    /// «- 5 пунктів» — не мінус (інакше тире-зв'язка перед сумою
    /// озвучилася б як від'ємне число). Діапазони («10-15») і слова з
    /// дефісом захищені lookbehind-ом: перед знаком стоїть цифра/літера.
    private static func normalizeArithmeticSigns(in text: String) -> String {
        // Юнікодні мінуси й тире, що прилягають до цифри, зводимо до
        // ASCII-дефіса (у класі — літеральні символи U+2212, U+2013, U+2014).
        var result = replacingMatches(in: text, pattern: #"[−–—](?=[0-9])"#) { _ in "-" }
        result = replacingMatches(in: result, pattern: #"(?<=[0-9])\s*\+\s*(?=[0-9])"#) { _ in " плюс " }
        result = replacingMatches(in: result, pattern: #"(?<![\p{L}\p{N}])\+(?=[0-9])"#) { _ in "плюс " }
        result = replacingMatches(in: result, pattern: #"(?<![\p{L}\p{N}])-(?=[0-9])"#) { _ in "мінус " }
        return result
    }

    /// «30 118 крапка 90», «9 000 крапка 00»: iOS передає крапку словом
    /// (доведено для дат логом пристрою 2026-07-21; суми — та сама механіка,
    /// аудит доступності, збірка 206). Лише згруповані тисячними розділювачами числа,
    /// щоб «Версія 1 крапка 18» лишилась недоторканою; ланцюжок «крапка …
    /// крапка» (версії, дати) відсікає lookahead.
    /// Розділювачі розрядів, якими iOS і банки групують тисячі: звичайний
    /// пробіл, нерозривний U+00A0 і вузький нерозривний U+202F. Swift-escape
    /// замість літеральних символів — редактори мовчки замінюють NBSP на
    /// пробіл (саме так зламався перший варіант цього проходу).
    private static let thousandsSeparatorClass = "[ \u{00A0}\u{202F}]"

    private static func normalizeVerbalizedDotDecimals(in text: String) -> String {
        replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}])([0-9]{1,3}(?:"# + thousandsSeparatorClass + #"[0-9]{3})+)\s+крапка\s+([0-9]{1,2})(?![\p{L}\p{N}]|\s+крапка)"#,
            options: []
        ) { match, source in
            guard
                let integerRange = Range(match.range(at: 1), in: source),
                let fractionRange = Range(match.range(at: 2), in: source)
            else { return nil }
            let integerDigits = String(source[integerRange]).filter(\.isNumber)
            let fractionDigits = String(source[fractionRange])
            guard let integerValue = Int(integerDigits) else { return nil }
            return decimalNumberToWords(integerPart: integerDigits, fractionPart: fractionDigits)
                ?? integerToWords(integerValue, feminineLastGroup: true)
        }
    }

    private static func normalizePhones(in text: String, readingMode: RHVoicePhoneNumberReadingMode) -> String {
        // Телефон у звичайному тексті: один або більше явних «+» і 7+ цифр
        // (з пробілами/дефісами/дужками). `telephoneDigitsToWords` зводить
        // кілька реальних плюсів до одного, не лишаючи сирий символ рушію.
        // Без цього правила суцільний «+380671232323» потрапляв у правило великих
        // чисел і читався мільйонами (build 187).
        // ⭐⭐05.10.2026 ЗАМІР НА ПРИСТРОЇ (журнал iPhone 12 / iOS 26.6.1, збірка 243,
        // `cap_whatsapp_2026-10-05_build243.txt`): WhatsApp
        // віддає номер БЕЗ знака «плюс» — рівно так:
        //     «  3 5 5,6 9,5 4 8,4 9 2 9»
        // Кожна цифра окремо, місцями кома. Правило чисел брало пари «5,6» і «8,4»
        // і читало «п'ять цілих шість десятих» — дефект підтверджено заміром.
        // Ознака, за якою це НЕ дріб: ланцюжок ОДИНОЧНИХ цифр через пробіл/кому,
        // щонайменше 9 цифр і щонайменше 2 коми. Справжній дріб так не виглядає
        // («0,9 кг» — 2 цифри; «1,5 2,3» — 4 цифри, одна кома в кожній парі).
        // Цілий ланцюжок доїжджає одним шматком — заміром видно, тому лагодимо тут.
        // ⭐⭐06.10.2026 ТЕСТ ЗЛОВИВ ДЕФЕКТ: у замірі 23.08 той самий ланцюжок приходив
        // ІЗ «плюсом» — «+ 3 8 0,9 7,3 4 4,9 1 6 1». Правило стояло першим, забирало
        // цифри ПІСЛЯ плюса і лишало сирий «+» рушію (правило з «плюсом» уже не мало
        // що ловити). Тому знак забираємо разом із ланцюжком: telephoneToWords
        // промовляє його словом «плюс». Обидві заміряні форми — з «+» і без — тут.
        // 19.10.2026, корпус 2.2: номер картки «4149 6090 1234 5678»
        // у ЗВИЧАЙНОМУ тексті читався тисячами — гілка «картка по цифрах» жила лише
        // в say-as telephone. Чотири групи по чотири цифри через пробіл або дефіс
        // сумою не бувають. Роздільник один і той самий у всьому записі.
        let withCards = replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}])[0-9]{4}([  \-])[0-9]{4}\1[0-9]{4}\1[0-9]{4}(?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            let content = String(source[range])
            // «Роки 2019 2020 2021 2022» — перелік років, а не картка (19.10).
            let groups = digitGroups(in: content)
            if groups.allSatisfy({ $0.hasPrefix("19") || $0.hasPrefix("20") }) { return nil }
            return telephoneDigitsToWords(content)
        }

        // Суцільний український номер «0673449161» (рівно 10 цифр, нуль попереду)
        // правило великих чисел читало мільйонами і губило нуль. Звичайне число
        // з нуля не починається — читаємо як номер, тими ж групами 3-3-2-2.
        let withSolidZeroPhones = replacingMatches(
            in: withCards,
            pattern: #"(?<![\p{L}\p{N}.,])0[0-9]{9}(?![\p{L}\p{N}]|[.,][0-9])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            return telephoneToWords(String(source[range]), readingMode: readingMode)
        }

        // Гаряча лінія «0800 500 500»: перша група з чотирьох цифр, тож правило
        // нижче («0» і до двох цифр) її не брало, і рушій читав «нуль вісім нуль нуль».
        let withHotlines = replacingMatches(
            in: withSolidZeroPhones,
            pattern: #"(?<![\p{L}\p{N}])0800(?:[  \-][0-9]{2,3}){2,3}(?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            return telephoneToWords(String(source[range]), readingMode: readingMode)
        }

        let withSpacedDigitChains = replacingMatches(
            in: withHotlines,
            pattern: #"(?<![\p{L}\p{N}])(?:\+[ \u00A0\u202F]*)?[0-9](?:[ \u00A0\u202F,][0-9]){8,}(?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            let content = String(source[range])
            guard content.filter({ $0 == "," }).count >= 2 else { return nil }
            return telephoneToWords(content, readingMode: readingMode)
        }

        // ⭐05.10.2026 WhatsApp віддає телефон РОЗІРВАНИМ: кожна цифра окремо,
        // групи розділені комами — «+ 3 8 0,9 7,3 4 4,9 1 6 1» (замір 23.08.2026,
        // ~20 входжень, злитим не прийшов ні разу). Правило чисел бачило в такому
        // ланцюжку «0,9» і читало десятковий дріб (31.08.2026).
        // Телефонне правило працює ДО правила чисел, тому ловимо ланцюжок тут.
        // Вузько НАВМИСНО: лише зі знаком «+» на початку, лише коли є кома,
        // лише від 7 цифр і лише коли це не сума з копійками («+12 345 678,90»).
        let withCommaSplitPhones = replacingMatches(
            in: withSpacedDigitChains,
            pattern: #"(?<![\p{L}\p{N}])\+[ \u00A0\u202F]*[0-9][0-9 \u00A0\u202F,\-()]{5,}[0-9](?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            let content = String(source[range])
            guard content.contains(","),
                  content.filter(\.isNumber).count >= 7,
                  !hasCents(in: content)
            else { return nil }
            return telephoneToWords(content, readingMode: readingMode)
        }

        let withPlusPrefixed = replacingMatches(
            in: withCommaSplitPhones,
            pattern: #"(?<![\p{L}\p{N}])\++[0-9][0-9\s\-()]{5,}[0-9](?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            let content = String(source[range])
            // 19.10.2026 (корпус 2.2): «+12 345 678,90», «+1 234 567 грн» — далі
            // копійки або валюта, тобто це сума; її забере правило сум нижче.
            let rest = source[range.upperBound...]
            if rest.range(of: #"^([.,][0-9]{2}(?![0-9])|[ \u00A0\u202F]*(грн|гривн|гривен|₴|UAH))"#,
                          options: [.regularExpression, .caseInsensitive]) != nil {
                return nil
            }
            guard content.filter(\.isNumber).count >= 7,
                  classifyTelephoneSayAsContent(content) == .phone
            else { return nil }
            return telephoneToWords(content, readingMode: readingMode)
        }

        // Якщо iOS передала номер з кодом 380 без знака, не вигадуємо «плюс»:
        // він міг бути озвучений системою окремо. Але сам номер лишається
        // телефоном, тож читаємо його цифрами, а не великим числом.
        let withBare380 = replacingMatches(
            in: withPlusPrefixed,
            pattern: #"(?<![\p{L}\p{N}+])380[0-9\s\-()]{5,}[0-9](?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            let content = String(source[range])
            guard content.filter(\.isNumber).count >= 10 else { return nil }
            return telephoneToWords(content, readingMode: readingMode)
        }

        // Other grouped phones with a leading zero (notably `067 344 91 61`)
        // arrive as ordinary text too. Keep this pattern deliberately narrow:
        // a broad whitespace matcher also captures decimal/fraction formatting.
        return replacingMatches(
            in: withBare380,
            pattern: "(?<![\\p{L}\\p{N}])0[0-9]{0,2}(?:[   \\-()]+[0-9]{1,3}){2,}(?![\\p{L}\\p{N}])",
            options: []
        ) { match, source in
            guard let range = Range(match.range, in: source) else { return nil }
            let content = String(source[range])
            guard classifyTelephoneSayAsContent(content) == .phone else { return nil }
            return telephoneToWords(content, readingMode: readingMode)
        }
    }

    /// Normalize only values with a thousands separator in ordinary text.
    /// The broad candidate match deliberately lets the common classifier see a
    /// whole phone number first, so fragments such as `97 148 98 92` are never
    /// mistaken for a monetary value.
    private static func normalizeGroupedAmounts(in text: String) -> String {
        let separator = "[   ]"
        let groupedInteger = "[0-9]{1,3}(?:\(separator)[0-9]{3})+"
        // 19.10.2026 (корпус 2.2): після коми буває 1–3 цифри («1 234 567,5 грн»,
        // «1 234,567») — кома в українському записі означає дріб. Після крапки —
        // лише копійки з двох цифр, як і раніше (крапка між цифрами — окреме рішення).
        let pattern = "(?<![\\p{L}\\p{N}])[+-]?\(groupedInteger)(?:,[0-9]{1,3}|[.][0-9]{2})?(?![\\p{L}\\p{N}])"
        return replacingMatches(in: text, pattern: pattern) { match in
            guard let range = Range(match.range, in: text) else { return nil }
            let candidate = String(text[range])
            guard !isEmbeddedInNumberToken(text, range: range) else { return nil }
            // «Телефон 97 148 98 92»: кандидат «97 148» — лише початок ряду груп.
            // Якщо одразу далі йде ще група цифр, це не окрема сума — не чіпаємо.
            let rest = text[range.upperBound...]
            if rest.range(of: "^\(separator)[0-9]", options: .regularExpression) != nil { return nil }
            let followedByCurrency = rest.range(
                of: #"^[ \u00A0\u202F]*(грн|гривн|гривен|₴|UAH)"#,
                options: [.regularExpression, .caseInsensitive]
            ) != nil

            let sign: String
            let value: String
            if candidate.first == "+" {
                sign = "плюс "
                value = String(candidate.dropFirst())
            } else if candidate.first == "-" {
                sign = "мінус "
                value = String(candidate.dropFirst())
            } else {
                sign = ""
                value = candidate
            }

            // Дробова частина з 1 або 3 цифр: класифікуємо лише цілу частину,
            // бо «,5» класифікатор вважав би ще однією групою номера.
            if let comma = value.firstIndex(of: ","),
               value[value.index(after: comma)...].count != 2 {
                let integerPart = String(value[..<comma])
                let fractionPart = String(value[value.index(after: comma)...])
                guard classifyTelephoneSayAsContent(integerPart) == .money
                        || (followedByCurrency && classifyTelephoneSayAsContent(integerPart) == .phone)
                else { return nil }
                let integerDigits = integerPart.filter(\.isNumber)
                guard let words = decimalNumberToWords(integerPart: integerDigits, fractionPart: fractionPart)
                        ?? Int(integerDigits).map({ integerToWords($0, feminineLastGroup: followedByCurrency) })
                else { return nil }
                return sign + words
            }

            // «123 456 789 грн»: понад 8 цифр класифікатор вважає номером (захист від
            // «380 971 489 892»). Слово валюти одразу після числа — це сума.
            let kind = classifyTelephoneSayAsContent(value)
            guard kind == .money || (kind == .phone && followedByCurrency),
                  let words = groupedMoneyToWords(value, feminine: followedByCurrency)
            else { return nil }
            return sign + words
        }
    }

    /// A candidate pattern must not begin halfway through a phone token with
    /// parentheses or spaces (for example `+380 (63) 389 34 65`).
    private static func isEmbeddedInNumberToken(_ source: String, range: Range<String.Index>) -> Bool {
        var index = range.lowerBound
        while index > source.startIndex {
            let previous = source.index(before: index)
            let character = source[previous]
            if character == " " || character == "\u{00A0}" || character == "\u{202F}" {
                index = previous
                continue
            }
            return character.isNumber || character == "+" || character == "-" || character == "(" || character == ")"
        }
        return false
    }

    private static func normalizeSplitDateSayAsBlocks(in ssml: String) -> String {
        let dateComponent = #"(?:[0-9]{1,4}|<say-as\b[^>]*>\s*[0-9]{1,4}\s*</say-as>)"#
        // Той самий необов'язковий день тижня, що й у normalizeDates: цей прохід
        // працює ПЕРШИМ по всьому SSML і без нього з'їдав дату, лишаючи «пт, » сирим.
        let weekdayPrefix = #"(?:(пн|вт|ср|чт|пт|сб|нд)\.?,?\s*)?"#
        let pattern = #"(?<![\p{L}\p{N}.,])"# + weekdayPrefix + #"("# + dateComponent + #")\.("# + dateComponent + #")\.("# + dateComponent + #")(?:\s+(?:року|р\.))?(?![\p{L}\p{N}]|[.,][0-9])"#

        return replacingMatches(
            in: ssml,
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) { match, source in
            guard
                let dayRange = Range(match.range(at: 2), in: source),
                let monthRange = Range(match.range(at: 3), in: source),
                let yearRange = Range(match.range(at: 4), in: source),
                let day = dateComponentValue(String(source[dayRange])),
                let month = dateComponentValue(String(source[monthRange])),
                let year = dateComponentValue(String(source[yearRange])),
                let dateWords = dateToWords(day: day, month: month, year: year)
            else { return nil }

            if match.range(at: 1).location != NSNotFound,
               let weekdayRange = Range(match.range(at: 1), in: source),
               let weekdayName = weekdayNames[String(source[weekdayRange]).lowercased()] {
                return "\(weekdayName), \(dateWords)"
            }
            return dateWords
        }
    }

    private static func dateComponentValue(_ component: String) -> Int? {
        let text = extractTextSegments(from: component).joined()
        let digits = (text.isEmpty ? component : text).filter(\.isNumber)
        return Int(digits)
    }

    private static func normalizeTelephoneSayAsBlocks(
        in ssml: String,
        datesAsWords: Bool = true,
        phoneReadingMode: RHVoicePhoneNumberReadingMode = .groups
    ) -> String {
        let withSplitDecimals = replacingMatches(
            in: ssml,
            pattern: #"([0-9]+),\s*<say-as\b(?=[^>]*\binterpret-as\s*=\s*["']telephone["'])[^>]*>\s*([0-9]+)\s*</say-as>"#,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) { match, source in
            guard
                let integerRange = Range(match.range(at: 1), in: source),
                let fractionRange = Range(match.range(at: 2), in: source)
            else { return nil }

            return decimalNumberToWords(integerPart: String(source[integerRange]), fractionPart: String(source[fractionRange]))
        }

        return replacingMatches(
            in: withSplitDecimals,
            pattern: #"<say-as\b(?=[^>]*\binterpret-as\s*=\s*["']telephone["'])[^>]*>(.*?)</say-as>"#,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) { match, source in
            guard let contentRange = Range(match.range(at: 1), in: source) else { return nil }

            let content = String(source[contentRange])
            if datesAsWords, let dateWords = dateStringToWords(content) {
                return dateWords
            }

            let digits = content.filter(\.isNumber)
            guard !digits.isEmpty else { return normalizeText(content) }

            switch classifyTelephoneSayAsContent(content) {
            case .phone:
                return telephoneToWords(content, readingMode: phoneReadingMode)
            case .money:
                // «+9 000.00» у say-as: сума зі знаком — знак не губимо.
                let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
                return groupedMoneyToWords(content).map { trimmedContent.hasPrefix("+") ? "плюс " + $0 : $0 }
            case .ordinary:
                // Keep an arithmetic plus literal; otherwise retain the old
                // behavior for a short standalone number in a telephone tag.
                if content.contains("+") { return normalizeText(content) }
            }

            guard let value = Int(digits) else { return nil }
            return integerToWords(value)
        }
    }

    private enum TelephoneSayAsKind {
        case phone
        case money
        case ordinary
    }

    /// iOS occasionally labels bank amounts as `telephone`. Apply the explicit
    /// agreed ordering below before accepting that label as a phone.
    private static func classifyTelephoneSayAsContent(_ content: String) -> TelephoneSayAsKind {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let groups = digitGroups(in: trimmed)
        guard !groups.isEmpty else { return .ordinary }

        let hasFinalCents = hasCents(in: trimmed)
        let groupsWithoutCents = hasFinalCents ? Array(groups.dropLast()) : groups
        if hasPlusImmediatelyBeforeDigit(in: trimmed) {
            // 19.10.2026 (корпус 2.2): «+12 345 678,90», «+9 000.00» —
            // копійки в номера не бувають, тож це сума. Без копійок «+1 250 000» від
            // номера не відрізнити — лишається телефоном, як і раніше.
            if hasFinalCents, isGroupedAmountShape(groupsWithoutCents) { return .money }
            return .phone
        }
        // An arithmetic plus (for example `10+ 453449161`) is not a phone sign.
        if trimmed.contains("+") { return .ordinary }
        if groups.first?.first == "0" { return .phone }
        // A two-digit first group is common in a grouped amount (`30 018`).
        // Telephone evidence is a two-digit group after the first one; the
        // final `,00` cents group is not telephone evidence.
        if groupsWithoutCents.dropFirst().contains(where: { $0.count == 2 }) { return .phone }
        if hasFinalCents { return .money }

        if groups.count > 1,
           (1...3).contains(groups[0].count),
           groups.dropFirst().allSatisfy({ $0.count == 3 }) {
            let totalDigits = groups.joined().count
            return totalDigits <= 8 ? .money : .phone
        }

        if groups.count == 1 {
            return groups[0].count >= 10 ? .phone : .ordinary
        }

        // Cards and non-money digit groups must stay separated, never become
        // one huge number.
        return .phone
    }

    /// «9 000», «12 345 678»: перша група 1–3 цифри, решта рівно по три.
    private static func isGroupedAmountShape(_ groups: [String]) -> Bool {
        guard let first = groups.first, (1...3).contains(first.count) else { return false }
        return groups.dropFirst().allSatisfy { $0.count == 3 }
    }

    private static func digitGroups(in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #"[0-9]+"#) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range, in: text).map { String(text[$0]) }
        }
    }

    private static func hasPlusImmediatelyBeforeDigit(in text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: #"\+[0-9]"#) else { return false }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }

    private static func hasCents(in text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: #"[,.][0-9]{2}\s*$"#) else { return false }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }

    /// `feminine` — рід останньої групи. 19.10.2026 (корпус 2.2):
    /// жіночий лише коли поруч гривня («одна тисяча одна гривня»), інакше чоловічий
    /// («1 001 користувач» → «одна тисяча один»). Блок say-as telephone контексту не
    /// бачить і лишає жіночий, як було (банківські суми).
    private static func groupedMoneyToWords(_ text: String, feminine: Bool = true) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let centsPattern = #"^(.+?)[,.]([0-9]{2})$"#
        if let regex = try? NSRegularExpression(pattern: centsPattern),
           let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)),
           let integerRange = Range(match.range(at: 1), in: trimmed),
           let centsRange = Range(match.range(at: 2), in: trimmed) {
            let integerDigits = String(trimmed[integerRange]).filter(\.isNumber)
            let fractionDigits = String(trimmed[centsRange])
            guard let integer = Int(integerDigits) else { return nil }
            // The input does not identify a currency. Treat a separator and two
            // digits as a regular decimal number instead of inventing hryvnias
            // and kopecks; a zero fraction is simply an integer.
            return decimalNumberToWords(integerPart: integerDigits, fractionPart: fractionDigits)
                ?? integerToWords(integer, feminineLastGroup: true)
        }

        let digits = trimmed.filter(\.isNumber)
        guard let value = Int(digits) else { return nil }
        return integerToWords(value, feminineLastGroup: feminine)
    }

    private static func dateMatchToWords(_ match: NSTextCheckingResult, in text: String) -> String? {
        guard
            let dayRange = Range(match.range(at: 1), in: text),
            let monthRange = Range(match.range(at: 2), in: text),
            let yearRange = Range(match.range(at: 3), in: text),
            let day = Int(String(text[dayRange])),
            let month = Int(String(text[monthRange])),
            let year = Int(String(text[yearRange]))
        else { return nil }

        return dateToWords(day: day, month: month, year: year)
    }

    private static func dateStringToWords(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^([0-9]{1,2})\.([0-9]{1,2})\.([1-2][0-9]{3})$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }

        let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard let match = regex.firstMatch(in: trimmed, range: nsRange) else { return nil }
        return dateMatchToWords(match, in: trimmed)
    }

    private static func dateToWords(day: Int, month: Int, year: Int) -> String? {
        guard
            (1...31).contains(day),
            (1...12).contains(month),
            (1000...2999).contains(year),
            let dayWords = dayOrdinalNeuter(day),
            let yearWords = yearOrdinalGenitive(year)
        else { return nil }

        let months = [
            "січня", "лютого", "березня", "квітня", "травня", "червня",
            "липня", "серпня", "вересня", "жовтня", "листопада", "грудня"
        ]

        return "\(dayWords) \(months[month - 1]) \(yearWords) року"
    }

    private static func dayOrdinalNeuter(_ day: Int) -> String? {
        let names = [
            1: "перше",
            2: "друге",
            3: "третє",
            4: "четверте",
            5: "п'яте",
            6: "шосте",
            7: "сьоме",
            8: "восьме",
            9: "дев'яте",
            10: "десяте",
            11: "одинадцяте",
            12: "дванадцяте",
            13: "тринадцяте",
            14: "чотирнадцяте",
            15: "п'ятнадцяте",
            16: "шістнадцяте",
            17: "сімнадцяте",
            18: "вісімнадцяте",
            19: "дев'ятнадцяте",
            20: "двадцяте",
            30: "тридцяте"
        ]

        if let name = names[day] {
            return name
        }

        guard (21...31).contains(day), let unit = names[day % 10] else { return nil }
        return "\(underThousandToWords((day / 10) * 10, feminine: false)) \(unit)"
    }

    private static func yearOrdinalGenitive(_ year: Int) -> String? {
        switch year {
        case 1000:
            return "тисячного"
        case 2000:
            return "двохтисячного"
        case 1001...1999:
            guard let rest = underThousandOrdinalGenitive(year - 1000) else { return nil }
            return "тисяча \(rest)"
        case 2001...2999:
            guard let rest = underThousandOrdinalGenitive(year - 2000) else { return nil }
            return "дві тисячі \(rest)"
        default:
            return nil
        }
    }

    private static func underThousandOrdinalGenitive(_ value: Int) -> String? {
        guard (1...999).contains(value) else { return nil }

        let unitNames = [
            1: "першого",
            2: "другого",
            3: "третього",
            4: "четвертого",
            5: "п'ятого",
            6: "шостого",
            7: "сьомого",
            8: "восьмого",
            9: "дев'ятого"
        ]
        let teenNames = [
            10: "десятого",
            11: "одинадцятого",
            12: "дванадцятого",
            13: "тринадцятого",
            14: "чотирнадцятого",
            15: "п'ятнадцятого",
            16: "шістнадцятого",
            17: "сімнадцятого",
            18: "вісімнадцятого",
            19: "дев'ятнадцятого"
        ]
        let tensNames = [
            20: "двадцятого",
            30: "тридцятого",
            40: "сорокового",
            50: "п'ятдесятого",
            60: "шістдесятого",
            70: "сімдесятого",
            80: "вісімдесятого",
            90: "дев'яностого"
        ]
        let hundredsNames = [
            100: "сотого",
            200: "двохсотого",
            300: "трьохсотого",
            400: "чотирьохсотого",
            500: "п'ятисотого",
            600: "шестисотого",
            700: "семисотого",
            800: "восьмисотого",
            900: "дев'ятисотого"
        ]

        if let name = unitNames[value] ?? teenNames[value] ?? tensNames[value] ?? hundredsNames[value] {
            return name
        }

        if value < 100 {
            let tens = (value / 10) * 10
            guard let unit = unitNames[value % 10] else { return nil }
            return "\(underThousandToWords(tens, feminine: false)) \(unit)"
        }

        let hundreds = (value / 100) * 100
        let rest = value % 100
        guard let restWords = underThousandOrdinalGenitive(rest) else { return nil }
        return "\(underThousandToWords(hundreds, feminine: false)) \(restWords)"
    }

    private static func decimalNumberToWords(integerPart: String, fractionPart: String) -> String? {
        guard
            let integerValue = Int(integerPart),
            let fractionValue = Int(fractionPart),
            fractionValue != 0
        else { return nil }

        let integerWords = integerToWords(integerValue, feminineLastGroup: true)
        let wholePartName = nounForm(for: integerValue, one: "ціла", few: "цілих", many: "цілих")
        let fractionWords = integerToWords(fractionValue, feminineLastGroup: true)
        let denominator = fractionalDenominatorName(digitCount: fractionPart.count, value: fractionValue)

        return "\(integerWords) \(wholePartName) \(fractionWords) \(denominator)"
    }

    /// «Масштаб 1:50 000» → «масштаб один до п'ятдесяти тисяч». Лише після слова-
    /// підказки (масштаб, співвідношення, пропорція): без нього «1:20» — це час,
    /// а час важливіший (19.10.2026, корпус 2.2).
    private static func normalizeScaleRatios(in text: String) -> String {
        let number = #"(?:[0-9]{1,3}(?:[ \u00A0\u202F][0-9]{3})+|[0-9]{1,6})"#
        return replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}])(масштаб\p{L}*|співвідношенн\p{L}*|пропорці\p{L}*)([\s:—–-]+)("# + number + #")\s*:\s*("# + number + #")(?![\p{L}\p{N}:])"#,
            options: [.caseInsensitive]
        ) { match, source in
            guard
                let wordRange = Range(match.range(at: 1), in: source),
                let gapRange = Range(match.range(at: 2), in: source),
                let leftRange = Range(match.range(at: 3), in: source),
                let rightRange = Range(match.range(at: 4), in: source),
                let left = Int(String(source[leftRange]).filter(\.isNumber)),
                let right = Int(String(source[rightRange]).filter(\.isNumber)),
                let rightWords = cardinalGenitive(right)
            else { return nil }
            return "\(source[wordRange])\(source[gapRange])\(integerToWords(left)) до \(rightWords)"
        }
    }

    /// Порядкове число з нарощенням: «5-му поверсі» → «п'ятому», «10-та» → «десята»,
    /// «2026-му» → «дві тисячі двадцять шостому» (корпус 2.2, 19.10.2026). Форму
    /// задає саме закінчення. Лише однозначні: «-х» («2-х» = «двох») і «-ма»
    /// («2-ма» = «двома») — кількісні, а «-а» («буд. 12-а») — літера адреси, їх не чіпаємо.
    enum OrdinalForm { case masculine, genitive, dative, feminine, feminineGenitive, feminineAccusative, neuter }

    static func ordinalForm(forSuffix suffix: String) -> OrdinalForm? {
        switch suffix.lowercased() {
        case "й", "ий": return .masculine
        case "го", "ого": return .genitive
        case "му", "ому": return .dative
        case "га", "ша", "та", "ва", "я": return .feminine
        case "ї", "ої": return .feminineGenitive
        case "у", "ту", "гу", "шу", "ву", "ю": return .feminineAccusative
        case "е", "є", "те", "ге", "ше", "ве": return .neuter
        default: return nil
        }
    }

    private static func normalizeOrdinalSuffixes(in text: String) -> String {
        replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}.,\-–—№])([0-9]{1,4})-([а-яіїєґА-ЯІЇЄҐ]{1,3})(?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard
                let numberRange = Range(match.range(at: 1), in: source),
                let suffixRange = Range(match.range(at: 2), in: source),
                let value = Int(String(source[numberRange])),
                let form = ordinalForm(forSuffix: String(source[suffixRange]))
            else { return nil }
            return ordinalWords(value, form: form)
        }
    }

    /// «двадцять п'ята», «дві тисячі двадцять шостому». Порядковим стає лише
    /// останнє слово. Круглі тисячі («1000-й») — інша будова слова, не беремо.
    static func ordinalWords(_ value: Int, form: OrdinalForm) -> String? {
        guard value > 0, value % 1000 != 0 else { return nil }
        let unitStems = [1: "перш", 2: "друг", 3: "трет", 4: "четверт", 5: "п'ят",
                         6: "шост", 7: "сьом", 8: "восьм", 9: "дев'ят"]
        let teenStems = [10: "десят", 11: "одинадцят", 12: "дванадцят", 13: "тринадцят", 14: "чотирнадцят",
                         15: "п'ятнадцят", 16: "шістнадцят", 17: "сімнадцят", 18: "вісімнадцят", 19: "дев'ятнадцят"]
        let tenStems = [2: "двадцят", 3: "тридцят", 4: "сороков", 5: "п'ятдесят",
                        6: "шістдесят", 7: "сімдесят", 8: "вісімдесят", 9: "дев'яност"]
        let hundredStems = [1: "сот", 2: "двохсот", 3: "трьохсот", 4: "чотирьохсот", 5: "п'ятисот",
                            6: "шестисот", 7: "семисот", 8: "восьмисот", 9: "дев'ятисот"]

        let lastTwo = value % 100
        let prefixValue: Int
        let stem: String
        var middle = ""
        if lastTwo != 0 {
            prefixValue = value - lastTwo
            if lastTwo < 10, let unit = unitStems[lastTwo] {
                stem = unit
            } else if let teen = teenStems[lastTwo] {
                stem = teen
            } else if lastTwo % 10 == 0, let ten = tenStems[lastTwo / 10] {
                stem = ten
            } else if let unit = unitStems[lastTwo % 10] {
                middle = underThousandToWords((lastTwo / 10) * 10, feminine: false)
                stem = unit
            } else { return nil }
        } else {
            prefixValue = value - (value % 1000)
            guard let hundred = hundredStems[(value % 1000) / 100] else { return nil }
            stem = hundred
        }

        let soft = stem == "трет"
        let ending: String
        switch form {
        case .masculine: ending = soft ? "ій" : "ий"
        case .genitive: ending = soft ? "ього" : "ого"
        case .dative: ending = soft ? "ьому" : "ому"
        case .feminine: ending = soft ? "я" : "а"
        case .feminineGenitive: ending = soft ? "ьої" : "ої"
        case .feminineAccusative: ending = soft ? "ю" : "у"
        case .neuter: ending = soft ? "є" : "е"
        }
        // «тисяча двадцять четвертий», а не «одна тисяча …» — як у роках (yearOrdinalGenitive).
        var prefix = prefixValue > 0 ? integerToWords(prefixValue) : ""
        if (1000...1999).contains(prefixValue), prefix.hasPrefix("одна ") { prefix.removeFirst("одна ".count) }
        let parts = [prefix, middle, stem + ending]
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Родовий відмінок кількісного числа 0…999 999: «до двадцяти», «до п'ятдесяти тисяч».
    private static func cardinalGenitive(_ value: Int) -> String? {
        guard (0...999_999).contains(value) else { return nil }
        if value == 0 { return "нуля" }
        let thousands = value / 1000
        let rest = value % 1000
        var parts: [String] = []
        if thousands == 1 {
            parts.append("тисячі")
        } else if thousands > 1 {
            guard let words = underThousandGenitive(thousands) else { return nil }
            parts.append(words)
            parts.append("тисяч")
        }
        if rest > 0 {
            guard let words = underThousandGenitive(rest) else { return nil }
            parts.append(words)
        }
        return parts.joined(separator: " ")
    }

    private static func underThousandGenitive(_ value: Int) -> String? {
        guard (1...999).contains(value) else { return nil }
        let units = ["", "одного", "двох", "трьох", "чотирьох", "п'яти", "шести", "семи", "восьми", "дев'яти"]
        let teens = ["десяти", "одинадцяти", "дванадцяти", "тринадцяти", "чотирнадцяти",
                     "п'ятнадцяти", "шістнадцяти", "сімнадцяти", "вісімнадцяти", "дев'ятнадцяти"]
        let tens = ["", "", "двадцяти", "тридцяти", "сорока", "п'ятдесяти",
                    "шістдесяти", "сімдесяти", "вісімдесяти", "дев'яноста"]
        let hundreds = ["", "ста", "двохсот", "трьохсот", "чотирьохсот", "п'ятисот",
                        "шестисот", "семисот", "восьмисот", "дев'ятисот"]
        var parts: [String] = []
        if value / 100 > 0 { parts.append(hundreds[value / 100]) }
        let rest = value % 100
        if (10...19).contains(rest) {
            parts.append(teens[rest - 10])
        } else {
            if rest / 10 > 0 { parts.append(tens[rest / 10]) }
            if rest % 10 > 0 { parts.append(units[rest % 10]) }
        }
        return parts.joined(separator: " ")
    }

    private static func normalizeTime(in text: String) -> String {
        // ЗАМІР 08.09.2026 (SPEECH_CORPUS): VoiceOver віддає час злиплим із
        // прийменником — «6вересня р.о21:23». Перед цифрами стоїть буква, і
        // правило часу мовчало. Відриваємо самостійне «о» від цифр ДО розбору.
        // «о» має бути окремим словом: у «було21:23» перед ним буква — не чіпаємо.
        let unglued = replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}])о(?=[0-9]{1,2}\s*(?::|двокрапка)\s*[0-9]{2}(?![\p{L}\p{N}:]))"#,
            options: []
        ) { _, _ in "о " }

        // Рішення Андрія 28.11.2026: після «о/об» — коротко, як говорять:
        // «о 9:30» → «о дев'ятій тридцять», «о 8:00» → «о восьмій»,
        // «о 11:05» → «об одинадцятій нуль п'ять» («об» перед голосною).
        // Нульова година сюди не йде — її читає загальне правило нижче.
        let withPreposition = replacingMatches(
            in: unglued,
            pattern: #"(?<![\p{L}])([Оо])(?:б)?\s+([0-9]{1,2})\s*(?::|двокрапка)\s*([0-9]{2})(?![\p{L}\p{N}:])"#,
            options: []
        ) { match, source in
            guard
                let prepRange = Range(match.range(at: 1), in: source),
                let hourRange = Range(match.range(at: 2), in: source),
                let minuteRange = Range(match.range(at: 3), in: source),
                let hour = Int(String(source[hourRange])),
                let minute = Int(String(source[minuteRange])),
                (1...23).contains(hour),
                (0...59).contains(minute),
                let nominative = hourOrdinalFeminine(hour)
            else { return nil }
            // Місцевий відмінок: змінюється лише останнє слово («двадцять перша» →
            // «двадцять першій»), закінчення «-а/-я» → «-ій».
            var words = nominative.split(separator: " ").map(String.init)
            guard var last = words.popLast(), let ending = last.last, ending == "а" || ending == "я" else { return nil }
            last.removeLast()
            words.append(last + "ій")
            let hourLocative = words.joined(separator: " ")
            let prepLetter = String(source[prepRange])
            let startsWithVowel = hourLocative.first.map { "аеєиіїоуюя".contains($0) } ?? false
            let preposition = startsWithVowel ? prepLetter + "б" : prepLetter
            if minute == 0 {
                return "\(preposition) \(hourLocative)"
            }
            let minuteWords = integerToWords(minute, feminineLastGroup: true)
            return minute < 10
                ? "\(preposition) \(hourLocative) нуль \(minuteWords)"
                : "\(preposition) \(hourLocative) \(minuteWords)"
        }

        // ГГ:ХХ, ГГ 0-23, ХХ рівно 2 цифри (інакше це не час, напр. рахунок «3:1»).
        return replacingMatches(
            in: withPreposition,
            // iOS при увiмкненiй пунктуацiї замiнює «:» словом «двокрапка»
            // (замiр 24.08.2026: «8 14 двокрапка 30»), i правило мовчало —
            // це й був давнiй баг «14:30». Ловимо обидвi форми.
            // Захист вiд рахункiв «3:1» лишається той самий: хвилини — РIВНО двi цифри.
            pattern: #"(?<![\p{L}\p{N}:])([0-9]{1,2})\s*(?::|двокрапка)\s*([0-9]{2})(?![\p{L}\p{N}:])"#,
            options: []
        ) { match, source in
            guard
                let hourRange = Range(match.range(at: 1), in: source),
                let minuteRange = Range(match.range(at: 2), in: source),
                let hour = Int(String(source[hourRange])),
                let minute = Int(String(source[minuteRange])),
                (0...23).contains(hour),
                (0...59).contains(minute),
                let hourWords = hourOrdinalFeminine(hour)
            else { return nil }

            // Дефект: «тривалість 1:05» ставала «перша година
            // п'ять хвилин». Запис той самий, що й час, — відрізняє лише сусіднє
            // слово. Якщо ліворуч у межах 24 знаків стоїть «тривал…» — це не час.
            if let matchRange = Range(match.range, in: source) {
                let lowerBound = source.index(matchRange.lowerBound,
                                              offsetBy: -24,
                                              limitedBy: source.startIndex) ?? source.startIndex
                let context = source[lowerBound..<matchRange.lowerBound].lowercased()
                if context.contains("тривал") { return nil }
            }

            // Рішення 28.09.2026: нульова година — калька, живою мовою так
            // не кажуть. Читаємо «нуль годин», решта годин лишається як була.
            let hourPhrase = hour == 0 ? "нуль годин" : "\(hourWords) година"

            if minute == 0 {
                return "\(hourPhrase) рівно"
            }

            let minuteWords = integerToWords(minute, feminineLastGroup: true)
            let minuteNoun = nounForm(for: minute, one: "хвилина", few: "хвилини", many: "хвилин")
            return "\(hourPhrase) \(minuteWords) \(minuteNoun)"
        }
    }

    /// «Київська обл.» → «Київська область». «обл.» неоднозначне («обл. рада» —
    /// обласна), тому в словнику його немає (коміт 3f2fa347). Розгортаємо лише
    /// одразу після назви області на -ська/-цька/-зька; відмінок — за закінченням
    /// назви. Скарга тестера 28.11.2026, збірка 255.
    /// Крапка скорочення лишається крапкою речення, якщо далі кінець тексту або
    /// нове речення з великої літери.
    private static func normalizeOblastAbbreviation(in text: String) -> String {
        replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}])(\p{L}+(?:ськ|цьк|зьк)(а|ої|ій|у|ою))\s+обл\.(?![\p{L}\p{N}])(?=(\s*$|\s+\p{Lu})?)"#,
            options: []
        ) { match, source in
            guard let nameRange = Range(match.range(at: 1), in: source),
                  let endingRange = Range(match.range(at: 2), in: source)
            else { return nil }
            let noun: String
            switch source[endingRange] {
            case "а", "у": noun = "область"
            case "ої", "ій": noun = "області"
            case "ою": noun = "областю"
            default: return nil
            }
            let endsSentence = match.range(at: 3).location != NSNotFound
            return "\(source[nameRange]) \(noun)\(endsSentence ? "." : "")"
        }
    }

    /// iOS frequently supplies compact duration labels such as `12 хв` and
    /// `45 сек` (charging state, media controls). Expand only an explicit
    /// number + Ukrainian unit so unrelated short words stay untouched.
    /// «250 грн» → «250 гривень». Узгоджує ФОРМУ слова з числом, самі цифри
    /// лишає як є — рушій читає їх правильно сам, а переписувати число словами
    /// означало б змінити й те, що сьогодні працює.
    ///
    /// Борг 30.09.2026: запис словника `AbbreviationDictionary` плаский
    /// («грн» → «гривні») і відмінка не знає, тому «250 грн» звучало
    /// «двісті пʼятдесят гривні». Це правило йде ДО словника й забирає випадок
    /// із числом собі; без числа «грн» і далі обробляє словник.
    ///
    /// Відмінок визначають ОСТАННІ дві цифри, тому для «30 118 грн» достатньо
    /// подивитись на «118». Дробові суми («19,99 грн») правило свідомо НЕ чіпає:
    /// там потрібна інша форма («гривні»), а число до нас доходить по-різному —
    /// це окрема робота, не ця.
    private static func normalizeCurrencyAbbreviations(in text: String) -> String {
        return replacingMatches(
            in: text,
            // Число може мати розділювачі тисяч (звичайний пробіл, нерозривний
            // U+00A0, вузький нерозривний U+202F). Ліворуч не можна мати літеру,
            // цифру, кому чи крапку — кома й крапка відсікають дробову частину.
            // 19.10.2026 (корпус 2.2): і суцільне число з 4+ цифр — «1500 грн»,
            // «12345 грн» — раніше не підходило, і словник давав пласке «гривні».
            pattern: #"(?<![\p{L}\p{N},.])([0-9]{1,3}(?:"# + thousandsSeparatorClass + #"[0-9]{3})+|[1-9][0-9]{0,11}|0)[[:space:]]+грн(\.)?(?=[^\p{L}\p{N}]|$)"#,
            options: [.caseInsensitive]
        ) { match, source in
            guard
                let numberRange = Range(match.range(at: 1), in: source)
            else { return nil }

            let numberText = String(source[numberRange])
            let digits = numberText.filter { $0.isNumber }
            guard let value = Int(digits) else { return nil }

            let noun = nounForm(for: value, one: "гривня", few: "гривні", many: "гривень")
            let punctuation = match.range(at: 2).location == NSNotFound ? "" : "."
            return "\(numberText) \(noun)\(punctuation)"
        }
    }

    /// Одиниці вимірювання (корпус 2.2, 19.10.2026): лише ОДНОЗНАЧНІ —
    /// кг, км, км/год, см, мм, мл, л, кВт — і лише одразу після числа. «м» (метр /
    /// місто), «г» (грам / рік), «т» (тонна / літера) навмисно НЕ тут. Цифри лишаємо —
    /// їх далі прочитає правило чисел; ставимо слово у формі за числом. Після дробу —
    /// родовий однини: «0,9 кг» → «0,9 кілограма».
    private static let measurementUnits: [(key: String, one: String, few: String, many: String, fraction: String, suffix: String)] = [
        ("км/год", "кілометр", "кілометри", "кілометрів", "кілометра", " на годину"),
        ("кг", "кілограм", "кілограми", "кілограмів", "кілограма", ""),
        ("км", "кілометр", "кілометри", "кілометрів", "кілометра", ""),
        ("см", "сантиметр", "сантиметри", "сантиметрів", "сантиметра", ""),
        ("мм", "міліметр", "міліметри", "міліметрів", "міліметра", ""),
        ("мл", "мілілітр", "мілілітри", "мілілітрів", "мілілітра", ""),
        ("кВт", "кіловат", "кіловати", "кіловатів", "кіловата", ""),
        ("л", "літр", "літри", "літрів", "літра", "")
    ]

    private static func normalizeMeasurementUnits(in text: String) -> String {
        let keys = measurementUnits.map { NSRegularExpression.escapedPattern(for: $0.key) }.joined(separator: "|")
        return replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N},.])([0-9]{1,3}(?:[ \u00A0\u202F][0-9]{3})+|[0-9]+(?:,[0-9]+)?)[ \u00A0\u202F]?("# + keys + #")(\.)?(?![\p{L}\p{N}/·*\-])"#,
            options: []
        ) { match, source in
            guard
                let numberRange = Range(match.range(at: 1), in: source),
                let unitRange = Range(match.range(at: 2), in: source),
                let unit = measurementUnits.first(where: { $0.key == String(source[unitRange]) })
            else { return nil }
            let number = String(source[numberRange])
            let noun: String
            if number.contains(",") {
                noun = unit.fraction
            } else {
                guard let value = Int(number.filter(\.isNumber)) else { return nil }
                noun = nounForm(for: value, one: unit.one, few: unit.few, many: unit.many)
            }
            let punctuation = match.range(at: 3).location == NSNotFound ? "" : "."
            return "\(number) \(noun)\(unit.suffix)\(punctuation)"
        }
    }

    private static func normalizeTimeUnitAbbreviations(in text: String) -> String {
        // «5 с» розгортаємо в секунди ЛИШЕ поруч із «хв»/«год» у тому ж тексті
        // (рядок тривалості «01 год 15 хв 5 с», аудит доступності, збірка 206): окреме
        // «с.» може бути «село» чи «сторінка» — його не чіпаємо.
        let hasClockContext = text.range(
            of: #"[0-9][[:space:]]+(хв|год)"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil

        let expanded = replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}])([0-9]{1,4})[[:space:]]+(хв|год|сек)(\.)?([^\p{L}\p{N}]|$)"#,
            options: [.caseInsensitive]
        ) { match, source in
            guard
                let valueRange = Range(match.range(at: 1), in: source),
                let unitRange = Range(match.range(at: 2), in: source),
                let suffixRange = Range(match.range(at: 4), in: source),
                let value = Int(String(source[valueRange]))
            else { return nil }

            let unit = String(source[unitRange]).lowercased()
            let numberWords = integerToWords(value, feminineLastGroup: true)
            let noun: String
            switch unit {
            case "хв":
                noun = nounForm(for: value, one: "хвилина", few: "хвилини", many: "хвилин")
            case "год":
                noun = nounForm(for: value, one: "година", few: "години", many: "годин")
            case "сек":
                noun = nounForm(for: value, one: "секунда", few: "секунди", many: "секунд")
            default:
                return nil
            }

            let punctuation = match.range(at: 3).location == NSNotFound ? "" : "."
            return "\(numberWords) \(noun)\(punctuation)\(source[suffixRange])"
        }

        guard hasClockContext else { return expanded }
        return replacingMatches(
            in: expanded,
            pattern: #"(?<![\p{L}\p{N}])([0-9]{1,4})[[:space:]]+с(\.)?(?=[^\p{L}\p{N}]|$)"#,
            options: []
        ) { match, source in
            guard
                let valueRange = Range(match.range(at: 1), in: source),
                let value = Int(String(source[valueRange]))
            else { return nil }

            let noun = nounForm(for: value, one: "секунда", few: "секунди", many: "секунд")
            let punctuation = match.range(at: 2).location == NSNotFound ? "" : "."
            return "\(integerToWords(value, feminineLastGroup: true)) \(noun)\(punctuation)"
        }
    }

    private static func hourOrdinalFeminine(_ hour: Int) -> String? {
        let names: [Int: String] = [
            0: "нульова", 1: "перша", 2: "друга", 3: "третя", 4: "четверта",
            5: "п'ята", 6: "шоста", 7: "сьома", 8: "восьма", 9: "дев'ята",
            10: "десята", 11: "одинадцята", 12: "дванадцята", 13: "тринадцята",
            14: "чотирнадцята", 15: "п'ятнадцята", 16: "шістнадцята", 17: "сімнадцята",
            18: "вісімнадцята", 19: "дев'ятнадцята", 20: "двадцята"
        ]
        if let name = names[hour] { return name }

        guard (21...23).contains(hour) else { return nil }
        let units: [Int: String] = [1: "перша", 2: "друга", 3: "третя"]
        guard let unit = units[hour % 10] else { return nil }
        return "двадцять \(unit)"
    }

    // Латинські ВЕЛИКІ абревіатури (VPN, LTE) — по буквах через наявний
    // EnglishLetter у spell.foma, а не спробою прочитати як слово (build 190).
    /// 19.10.2026 (корпус 2.2): римське число з нарощенням («XXI-го») — порядкове.
    /// Решта великих латинських слів — як і раніше: тег `<say-as characters>`
    /// розділювач викидає, і рушій читає сам (зазвичай англійськими назвами літер:
    /// «HTML» → «ейч ті ем ел»). Ті, що рушій читає словом («API» → «апі»), —
    /// у прихованих варіантах словника замін (`AbbreviationDictionary.variantEntries`).
    private static func normalizeLatinAbbreviations(in text: String) -> String {
        let withCyrillicRomans = normalizeCyrillicRomanNumerals(in: text)
        return replacingMatches(
            in: withCyrillicRomans,
            pattern: #"\b([A-Z]{2,})\b(?:-([а-яіїєґ]{1,3})(?![\p{L}\p{N}]))?"#,
            options: []
        ) { match, source in
            guard let tokenRange = Range(match.range(at: 1), in: source) else { return nil }
            let token = String(source[tokenRange])
            let suffix = Range(match.range(at: 2), in: source).map { String(source[$0]) }
            // Римське число рушій намагався читати як слово («III» → «айіі»,
            // аудит доступності, збірка 206) — тепер читаємо числом.
            if isPureRomanNumeralToken(token) {
                guard let value = romanNumeralValue(token) else { return nil }
                return romanWithSuffix(value, suffix: suffix)
            }
            return #"<say-as interpret-as="characters">"# + token + "</say-as>" + (suffix.map { "-" + $0 } ?? "")
        }
    }

    /// «XXI-го століття» → «двадцять першого»; без нарощення — кількісне, як і раніше.
    private static func romanWithSuffix(_ value: Int, suffix: String?) -> String {
        if let suffix, let form = ordinalForm(forSuffix: suffix), let words = ordinalWords(value, form: form) {
            return words
        }
        return integerToWords(value) + (suffix.map { "-" + $0 } ?? "")
    }

    /// «Розділ ІІІ», «ХХІ століття»: римські числа, набрані кириличними «І» і «Х»
    /// (візуальні двійники латинських). Лише від двох літер і лише з І/Х/V:
    /// одиночне «І» — це сполучник «і», його не чіпаємо (19.10.2026).
    private static func normalizeCyrillicRomanNumerals(in text: String) -> String {
        replacingMatches(
            in: text,
            pattern: #"(?<![\p{L}\p{N}])([ІХIVX]{2,})(?:-([а-яіїєґ]{1,3}))?(?![\p{L}\p{N}])"#,
            options: []
        ) { match, source in
            guard let tokenRange = Range(match.range(at: 1), in: source) else { return nil }
            let token = String(source[tokenRange])
            guard token.contains(where: { $0 == "І" || $0 == "Х" }) else { return nil }
            let latin = String(token.map { $0 == "І" ? "I" : ($0 == "Х" ? "X" : $0) })
            guard isPureRomanNumeralToken(latin), let value = romanNumeralValue(latin) else { return nil }
            let suffix = Range(match.range(at: 2), in: source).map { String(source[$0]) }
            return romanWithSuffix(value, suffix: suffix)
        }
    }

    private static func isPureRomanNumeralToken(_ token: String) -> Bool {
        let romanChars = Set("IVXLCDM")
        return !token.isEmpty && token.allSatisfy { romanChars.contains($0) }
    }

    /// Токени, що Є канонічними римськими числами, але в живих текстах майже
    /// завжди означають інше: розмір одягу XL, резюме CV, диск CD, копія CC
    /// тощо (інакше «Розмір XL» читався б «Розмір сорок»). Їх лишаємо
    /// сирими — як було до фіксу.
    private static let romanLookalikeAbbreviations: Set<String> = [
        "CD", "CV", "XL", "CC", "CM", "MM", "ML", "DL", "DC", "LI", "CI",
        "CL", "MC", "MD", "MI", "DI", "DIV", "MIX", "MID", "LIV", "XXL", "XXX"
    ]

    /// «III» → «три». Лише канонічні римські числа; некоректний набір
    /// римських літер («VVX») лишаємо як був.
    private static func romanNumeralValue(_ token: String) -> Int? {
        guard !romanLookalikeAbbreviations.contains(token) else { return nil }
        guard token.range(
            of: #"^(?=.)M{0,3}(CM|CD|D?C{0,3})(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})$"#,
            options: .regularExpression
        ) != nil else { return nil }

        let values: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000]
        var total = 0
        var previous = 0
        for character in token.reversed() {
            guard let value = values[character] else { return nil }
            total += value < previous ? -value : value
            previous = max(previous, value)
        }
        guard total > 0 else { return nil }
        return total
    }

    private static func hasDigitSeparator(in text: String) -> Bool {
        let pattern = #"[0-9][\s\-()]+[0-9]"#
        return (try? NSRegularExpression(pattern: pattern))
            .map { regex in
                let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
                return regex.firstMatch(in: text, range: nsRange) != nil
            } ?? false
    }

    private static func telephoneToWords(_ text: String, readingMode: RHVoicePhoneNumberReadingMode) -> String {
        switch readingMode {
        case .groups:
            return telephoneGroupsToWords(text)
        case .digits:
            return telephoneDigitsToWords(text)
        }
    }

    private static func telephoneGroupsToWords(_ text: String) -> String {
        var groups: [[Character]] = []
        var current: [Character] = []
        var hasPlus = false
        for character in text {
            if character == "+" {
                hasPlus = true
            } else if character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                groups.append(current)
                current.removeAll()
            }
        }
        if !current.isEmpty { groups.append(current) }

        // ⭐06.10.2026, складання 244: у WhatsApp номер звучав цифрами, режим
        // «групами» не діяв. Причина була тут: номер
        // приходить ланцюжком ОДИНОЧНИХ цифр, кожна цифра ставала «групою» з однієї
        // цифри, і режим «групами» звучав як режим «по цифрах». Ланцюжок одиночних
        // цифр — це той самий суцільний номер, тільки з пробілами, тому зводимо його
        // докупи і ріжемо своїми розмірами груп.
        if groups.count >= 9, groups.allSatisfy({ $0.count == 1 }) {
            groups = [groups.flatMap { $0 }]
        }

        if groups.count == 1, let solid = groups.first, solid.count >= 9 {
            groups = regroupSolidPhoneDigits(solid)
        }

        // A standard bank card is recorded digit by digit, unlike a telephone
        // number whose existing groups are useful as whole numbers.
        if groups.count == 4, groups.allSatisfy({ $0.count == 4 }) {
            return telephoneDigitsToWords(text)
        }

        let spokenGroups = groups.compactMap { phoneGroupToWords(String($0)) }
        let body = spokenGroups.joined(separator: ", ")
        return hasPlus ? (body.isEmpty ? "плюс" : "плюс " + body) : body
    }

    private static func phoneGroupToWords(_ group: String) -> String? {
        guard !group.isEmpty else { return nil }
        let leadingZeroCount = group.prefix { $0 == "0" }.count
        let remainder = String(group.dropFirst(leadingZeroCount))
        let zeroPrefix = Array(repeating: "нуль", count: leadingZeroCount)
        guard !remainder.isEmpty else { return zeroPrefix.joined(separator: " ") }
        guard let value = Int(remainder) else { return nil }
        return (zeroPrefix + [integerToWords(value)]).joined(separator: " ")
    }

    private static func telephoneDigitsToWords(_ text: String) -> String {
        let digitWords: [Character: String] = [
            "0": "нуль",
            "1": "один",
            "2": "два",
            "3": "три",
            "4": "чотири",
            "5": "п'ять",
            "6": "шість",
            "7": "сім",
            "8": "вісім",
            "9": "дев'ять"
        ]

        // Групи цифр розділяємо комами — рушій робить на них природні паузи,
        // так номер легше сприймати і записувати (build 187).
        // Межі груп: наявні розділювачі; суцільний номер групуємо самі.
        var groups: [[Character]] = []
        var current: [Character] = []
        var hasPlus = false
        for character in text {
            if character == "+" {
                hasPlus = true
            } else if digitWords[character] != nil {
                current.append(character)
            } else if !current.isEmpty {
                groups.append(current)
                current.removeAll()
            }
        }
        if !current.isEmpty { groups.append(current) }

        if groups.count == 1, let solid = groups.first, solid.count >= 9 {
            groups = regroupSolidPhoneDigits(solid)
        }

        let spokenGroups = groups
            .map { group in group.compactMap { digitWords[$0] }.joined(separator: " ") }
            .filter { !$0.isEmpty }

        let body = spokenGroups.joined(separator: ", ")
        if hasPlus {
            return body.isEmpty ? "плюс" : "плюс " + body
        }
        return body
    }

    /// Коди країн за довідником ITU-T E.164. Набір БЕЗПРЕФІКСНИЙ за побудовою:
    /// жоден код не є початком іншого, тому «найдовше співпадіння» дає однозначну
    /// відповідь і вгадувати не треба. Таблиця статична, нікуди не ходить.
    /// ⭐06.10.2026: коди країн треба розуміти, щоб правильно їх відділяти —
    /// номер «+1 220 330 555» звучав правильно
    /// лише тому, що пробіли вже стояли у тексті; суцільний номер ми різали по три
    /// і розрізали код країни навпіл.
    private static let countryCallingCodes: Set<String> = [
        "1", "7", "20", "27", "30", "31", "32", "33", "34", "36", "39", "40", "41", "43", "44",
        "45", "46", "47", "48", "49", "51", "52", "53", "54", "55", "56", "57", "58", "60", "61",
        "62", "63", "64", "65", "66", "81", "82", "84", "86", "90", "91", "92", "93", "94", "95",
        "98", "211", "212", "213", "216", "218", "220", "221", "222", "223", "224", "225", "226",
        "227", "228", "229", "230", "231", "232", "233", "234", "235", "236", "237", "238", "239",
        "240", "241", "242", "243", "244", "245", "246", "248", "249", "250", "251", "252", "253",
        "254", "255", "256", "257", "258", "260", "261", "262", "263", "264", "265", "266", "267",
        "268", "269", "290", "291", "297", "298", "299", "350", "351", "352", "353", "354", "355",
        "356", "357", "358", "359", "370", "371", "372", "373", "374", "375", "376", "377", "378",
        "379", "380", "381", "382", "383", "385", "386", "387", "389", "420", "421", "423", "500",
        "501", "502", "503", "504", "505", "506", "507", "508", "509", "590", "591", "592", "593",
        "594", "595", "596", "597", "598", "599", "670", "672", "673", "674", "675", "676", "677",
        "678", "679", "680", "681", "682", "683", "685", "686", "687", "688", "689", "690", "691",
        "692", "850", "852", "853", "855", "856", "880", "886", "960", "961", "962", "963", "964",
        "965", "966", "967", "968", "970", "971", "972", "973", "974", "975", "976", "977", "992",
        "993", "994", "995", "996", "998"
    ]

    /// Найдовше співпадіння на початку: спершу три цифри, потім дві, потім одна.
    private static func countryCodePrefix(_ digits: [Character]) -> String? {
        for length in [3, 2, 1] where digits.count > length + 5 {
            let candidate = String(digits.prefix(length))
            if countryCallingCodes.contains(candidate) { return candidate }
        }
        return nil
    }


    private static func regroupSolidPhoneDigits(_ digits: [Character]) -> [[Character]] {
        var sizes: [Int]
        if digits.count == 12, digits.starts(with: ["3", "8", "0"]) {
            sizes = [2, 3, 3, 2, 2]        // 38 067 344 91 61
        } else if digits.count == 10, digits.starts(with: ["0", "8", "0", "0"]) {
            sizes = [4, 3, 3]              // 0800 500 500 — гаряча лінія
        } else if digits.count == 10, digits.first == "0" {
            sizes = [3, 3, 2, 2]           // 067 344 91 61
        } else if let code = countryCodePrefix(digits) {
            // ⭐06.10.2026, рішення після проби на 245: код, потім по три
            // цифри, потім те, що лишилось у кінці — може бути дві цифри, може одна.
            // Не «як принято в тій країні» (обичаї нам невідомі), а як ЗРУЧНО СЛУХАТИ.
            // Межі груп однакові для обох положень перемикача: у «групами» кожна група
            // звучить числом, у «по цифрах» — цифрами з паузою на тих самих межах.
            sizes = [code.count]
            var remaining = digits.count - code.count
            while remaining >= 3 {
                sizes.append(3)
                remaining -= 3
            }
            if remaining > 0 { sizes.append(remaining) }
        } else {
            sizes = []
            var remaining = digits.count
            while remaining > 4 {
                sizes.append(3)
                remaining -= 3
            }
            if remaining == 4 {
                sizes.append(2)
                sizes.append(2)
            } else if remaining > 0 {
                sizes.append(remaining)
            }
        }

        var result: [[Character]] = []
        var index = 0
        for size in sizes {
            let end = min(index + size, digits.count)
            guard index < end else { break }
            result.append(Array(digits[index..<end]))
            index = end
        }
        if index < digits.count {
            result.append(Array(digits[index...]))
        }
        return result
    }

    private static func replacingMatches(
        in text: String,
        pattern: String,
        transform: (NSTextCheckingResult) -> String?
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: nsRange).reversed()
        var result = text

        for match in matches {
            guard let replacement = transform(match), let range = Range(match.range, in: result) else {
                continue
            }
            result.replaceSubrange(range, with: replacement)
        }

        return result
    }

    private static func replacingMatches(
        in text: String,
        pattern: String,
        options: NSRegularExpression.Options,
        transform: (NSTextCheckingResult, String) -> String?
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return text }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: nsRange).reversed()
        var result = text

        for match in matches {
            guard let replacement = transform(match, text), let range = Range(match.range, in: result) else {
                continue
            }
            result.replaceSubrange(range, with: replacement)
        }

        return result
    }

    private static func integerToWords(_ value: Int, feminineLastGroup: Bool = false) -> String {
        guard value != 0 else { return "нуль" }
        guard value > 0 else { return "мінус \(integerToWords(abs(value), feminineLastGroup: feminineLastGroup))" }

        let groups = [
            (1_000_000_000, "мільярд", "мільярди", "мільярдів", false),
            (1_000_000, "мільйон", "мільйони", "мільйонів", false),
            (1_000, "тисяча", "тисячі", "тисяч", true)
        ]

        var remainder = value
        var parts: [String] = []

        for group in groups {
            let count = remainder / group.0
            guard count > 0 else { continue }

            parts.append(underThousandToWords(count, feminine: group.4))
            parts.append(nounForm(for: count, one: group.1, few: group.2, many: group.3))
            remainder %= group.0
        }

        if remainder > 0 {
            parts.append(underThousandToWords(remainder, feminine: feminineLastGroup))
        }

        return parts.joined(separator: " ")
    }

    private static func underThousandToWords(_ value: Int, feminine: Bool) -> String {
        let hundreds = [
            "", "сто", "двісті", "триста", "чотириста",
            "п'ятсот", "шістсот", "сімсот", "вісімсот", "дев'ятсот"
        ]
        let tens = [
            "", "", "двадцять", "тридцять", "сорок",
            "п'ятдесят", "шістдесят", "сімдесят", "вісімдесят", "дев'яносто"
        ]
        let teens = [
            "десять", "одинадцять", "дванадцять", "тринадцять", "чотирнадцять",
            "п'ятнадцять", "шістнадцять", "сімнадцять", "вісімнадцять", "дев'ятнадцять"
        ]
        let unitsMasculine = ["", "один", "два", "три", "чотири", "п'ять", "шість", "сім", "вісім", "дев'ять"]
        let unitsFeminine = ["", "одна", "дві", "три", "чотири", "п'ять", "шість", "сім", "вісім", "дев'ять"]

        var parts: [String] = []
        let hundred = value / 100
        let rest = value % 100

        if hundred > 0 {
            parts.append(hundreds[hundred])
        }

        if (10...19).contains(rest) {
            parts.append(teens[rest - 10])
        } else {
            let ten = rest / 10
            let unit = rest % 10
            if ten > 0 {
                parts.append(tens[ten])
            }
            if unit > 0 {
                parts.append((feminine ? unitsFeminine : unitsMasculine)[unit])
            }
        }

        return parts.joined(separator: " ")
    }

    private static func fractionalDenominatorName(digitCount: Int, value: Int) -> String {
        switch digitCount {
        case 1:
            return nounForm(for: value, one: "десята", few: "десятих", many: "десятих")
        case 2:
            return nounForm(for: value, one: "сота", few: "сотих", many: "сотих")
        case 3:
            return nounForm(for: value, one: "тисячна", few: "тисячних", many: "тисячних")
        case 4:
            return nounForm(for: value, one: "десятитисячна", few: "десятитисячних", many: "десятитисячних")
        case 5:
            return nounForm(for: value, one: "стотисячна", few: "стотисячних", many: "стотисячних")
        case 6:
            return nounForm(for: value, one: "мільйонна", few: "мільйонних", many: "мільйонних")
        case 7:
            return nounForm(for: value, one: "десятимільйонна", few: "десятимільйонних", many: "десятимільйонних")
        case 8:
            return nounForm(for: value, one: "стомільйонна", few: "стомільйонних", many: "стомільйонних")
        case 9:
            return nounForm(for: value, one: "мільярдна", few: "мільярдних", many: "мільярдних")
        case 10:
            return nounForm(for: value, one: "десятимільярдна", few: "десятимільярдних", many: "десятимільярдних")
        case 11:
            return nounForm(for: value, one: "стомільярдна", few: "стомільярдних", many: "стомільярдних")
        case 12:
            return nounForm(for: value, one: "трильйонна", few: "трильйонних", many: "трильйонних")
        default:
            return ""
        }
    }

    /// Нуль попереду («03», «004») — ознака дати чи коду, а не дробу.
    private static func hasLeadingZero(_ digits: String) -> Bool {
        digits.count > 1 && digits.hasPrefix("0")
    }

    private static func simpleFractionToWords(numerator: Int, denominator: Int) -> String? {
        guard numerator > 0, denominator > 1 else { return nil }
        guard let denominatorWords = simpleFractionDenominatorName(denominator, numerator: numerator) else {
            return nil
        }

        return "\(integerToWords(numerator, feminineLastGroup: true)) \(denominatorWords)"
    }

    private static func simpleFractionDenominatorName(_ denominator: Int, numerator: Int) -> String? {
        guard denominator > 1, denominator < 100 else { return nil }

        let useSingular = usesSingularFractionDenominator(for: numerator)

        if denominator < 20 {
            let names = [
                2: ("друга", "других"),
                3: ("третя", "третіх"),
                4: ("четверта", "четвертих"),
                5: ("п'ята", "п'ятих"),
                6: ("шоста", "шостих"),
                7: ("сьома", "сьомих"),
                8: ("восьма", "восьмих"),
                9: ("дев'ята", "дев'ятих"),
                10: ("десята", "десятих"),
                11: ("одинадцята", "одинадцятих"),
                12: ("дванадцята", "дванадцятих"),
                13: ("тринадцята", "тринадцятих"),
                14: ("чотирнадцята", "чотирнадцятих"),
                15: ("п'ятнадцята", "п'ятнадцятих"),
                16: ("шістнадцята", "шістнадцятих"),
                17: ("сімнадцята", "сімнадцятих"),
                18: ("вісімнадцята", "вісімнадцятих"),
                19: ("дев'ятнадцята", "дев'ятнадцятих")
            ]
            guard let forms = names[denominator] else { return nil }
            return useSingular ? forms.0 : forms.1
        }

        if denominator % 10 == 0 {
            let names = [
                20: ("двадцята", "двадцятих"),
                30: ("тридцята", "тридцятих"),
                40: ("сорокова", "сорокових"),
                50: ("п'ятдесята", "п'ятдесятих"),
                60: ("шістдесята", "шістдесятих"),
                70: ("сімдесята", "сімдесятих"),
                80: ("вісімдесята", "вісімдесятих"),
                90: ("дев'яноста", "дев'яностих")
            ]
            guard let forms = names[denominator] else { return nil }
            return useSingular ? forms.0 : forms.1
        }

        let tensWords = underThousandToWords((denominator / 10) * 10, feminine: false)
        let unit = denominator % 10
        let unitNames = [
            1: ("перша", "перших"),
            2: ("друга", "других"),
            3: ("третя", "третіх"),
            4: ("четверта", "четвертих"),
            5: ("п'ята", "п'ятих"),
            6: ("шоста", "шостих"),
            7: ("сьома", "сьомих"),
            8: ("восьма", "восьмих"),
            9: ("дев'ята", "дев'ятих")
        ]
        guard let forms = unitNames[unit] else { return nil }
        return "\(tensWords) \(useSingular ? forms.0 : forms.1)"
    }

    private static func usesSingularFractionDenominator(for numerator: Int) -> Bool {
        let lastTwo = abs(numerator) % 100
        let last = abs(numerator) % 10
        return last == 1 && !(11...14).contains(lastTwo)
    }

    private static func nounForm(for value: Int, one: String, few: String, many: String) -> String {
        let lastTwo = abs(value) % 100
        let last = abs(value) % 10

        if (11...14).contains(lastTwo) {
            return many
        }
        if last == 1 {
            return one
        }
        if (2...4).contains(last) {
            return few
        }
        return many
    }

    private static func extractTextSegments(from ssml: String) -> [String] {
        var segments: [String] = []
        var textSegment = ""
        var insideTag = false

        for character in ssml {
            if insideTag {
                if character == ">" {
                    insideTag = false
                }
            } else if character == "<" {
                if !textSegment.isEmpty {
                    segments.append(textSegment)
                    textSegment.removeAll(keepingCapacity: true)
                }
                insideTag = true
            } else {
                textSegment.append(character)
            }
        }

        if !textSegment.isEmpty {
            segments.append(textSegment)
        }

        return segments
    }
}
