import XCTest

final class RHVoiceApostropheNormalizerTests: XCTestCase {
    func testApostropheVariantsNormalizeToAsciiApostrophe() {
        let variants = [
            "&apos;",
            "&#39;",
            "&#x27;",
            "&#X27;",
            "&#96;",
            "&#x60;",
            "&#X60;",
            "&grave;",
            "\u{0027}",
            "\u{2019}",
            "\u{2018}",
            "\u{2032}",
            "\u{02BC}",
            "\u{00B4}",
            "\u{FF07}",
            "\u{0060}"
        ]

        for variant in variants {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeText("п\(variant)ятниця"),
                "п'ятниця",
                "Failed to normalize \(variant.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " "))"
            )
        }
    }

    func testWordsNormalizeToEngineApostrophe() {
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeText("п'ятниця"), "п'ятниця")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeText("п’ятниця"), "п'ятниця")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeText("п&apos;ятниця"), "п'ятниця")
    }

    func testStandaloneApostropheRequestSpeaksApostrophe() {
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("'"), "прямий апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("’"), "правий апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("‘"), "лівий апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("`"), "зворотний апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("&#96;"), "зворотний апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("&#x60;"), "зворотний апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("&grave;"), "зворотний апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("<speak><voice name=\"x\">`</voice></speak>"), "зворотний апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("<speak><voice name=\"x\">ʼ</voice></speak>"), "апостроф")
    }

    func testStandaloneApostropheDoesNotRewriteWords() {
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("п'ятниця"))
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("<speak>ім'я</speak>"))
    }

    func testSSMLTagsAreNotModified() {
        let ssml = "<speak><tag value=\"п&apos;ятниця\">м'ясо</tag></speak>"

        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(ssml),
            "<speak><tag value=\"п&apos;ятниця\">м'ясо</tag></speak>"
        )
    }

    func testNormalizationIsIdempotent() {
        let normalized = "ім'я об'єкт сім'я"

        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeText(normalized), normalized)
    }

    func testLargeIntegersNormalizeToWordsInTextSegments() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Число 12345 готове."),
            "Число дванадцять тисяч триста сорок п'ять готове."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Число 123456 готове."),
            "Число сто двадцять три тисячі чотириста п'ятдесят шість готове."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Число 1234567 готове."),
            "Число один мільйон двісті тридцять чотири тисячі п'ятсот шістдесят сім готове."
        )
    }

    func testFourDigitYearsAreNotNormalizedAsLargeIntegers() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Рік 2026 готовий."),
            "Рік 2026 готовий."
        )
    }

    func testReportedLargeIntegersNormalizeInsideMarkdownList() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("* 145928\n* 3025471\n* 25896314\n* 104857600\n* 9531847206"),
            "* сто сорок п'ять тисяч дев'ятсот двадцять вісім\n* три мільйони двадцять п'ять тисяч чотириста сімдесят один\n* двадцять п'ять мільйонів вісімсот дев'яносто шість тисяч триста чотирнадцять\n* сто чотири мільйони вісімсот п'ятдесят сім тисяч шістсот\n* дев'ять мільярдів п'ятсот тридцять один мільйон вісімсот сорок сім тисяч двісті шість"
        )
    }

    func testDecimalFractionsNormalizeToUkrainianFractionWords() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 0,1."),
            "Значення нуль цілих одна десята."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 1,5."),
            "Значення одна ціла п'ять десятих."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 2,08."),
            "Значення дві цілих вісім сотих."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 4,1006."),
            "Значення чотири цілих одна тисяча шість десятитисячних."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 2,000001."),
            "Значення дві цілих одна мільйонна."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 3,1234567."),
            "Значення три цілих один мільйон двісті тридцять чотири тисячі п'ятсот шістдесят сім десятимільйонних."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 4,000000000001."),
            "Значення чотири цілих одна трильйонна."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 124,000005."),
            "Значення сто двадцять чотири цілих п'ять мільйонних."
        )
    }

    func testFullDotDatesNormalizeToUkrainianWords() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("10.07.2026"),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("01.01.2000"),
            "перше січня двохтисячного року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("31.12.1999"),
            "тридцять перше грудня тисяча дев'ятсот дев'яносто дев'ятого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("23.08.1991"),
            "двадцять третє серпня тисяча дев'ятсот дев'яносто першого року"
        )
    }

    func testFullDotDatesNormalizeInsideSentencesAndSayAs() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Звіт здано 05.07.2026 вчасно."),
            "Звіт здано п'яте липня дві тисячі двадцять шостого року вчасно."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 10.07.2026."),
            "Дата десяте липня дві тисячі двадцять шостого року."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">10.07.2026</say-as>"#),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="date">10.07.2026</say-as>"#),
            #"<say-as interpret-as="date">десяте липня дві тисячі двадцять шостого року</say-as>"#
        )
    }

    func testFullDotDatesSplitBySayAsTagsNormalizeToUkrainianWords() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"10.07.<say-as interpret-as="telephone">2026</say-as>"#),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">10</say-as>.<say-as interpret-as="telephone">07</say-as>.<say-as interpret-as="telephone">2026</say-as>"#),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<speak>Звіт здано 05.07.<say-as interpret-as="telephone">2026</say-as> вчасно.</speak>"#),
            "<speak>Звіт здано п'яте липня дві тисячі двадцять шостого року вчасно.</speak>"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<speak>Звіт здано 10.07.<say-as interpret-as="telephone">2026</say-as>.</speak>"#),
            "<speak>Звіт здано десяте липня дві тисячі двадцять шостого року.</speak>"
        )
    }

    func testFullDotDatesSplitBySayAsTagsWithExtraAttributesNormalize() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"10.07.<say-as interpret-as="telephone" format="digits">2026</say-as>"#),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"10.07.<say-as format="digits" interpret-as="characters"> 2026 </say-as>"#),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="number" detail="2">10</say-as>.<say-as interpret-as="number" detail="2">07</say-as>.<say-as interpret-as="number" detail="4">2026</say-as>"#),
            "десяте липня дві тисячі двадцять шостого року"
        )
    }

    func testVerbalizedDotDatesFromIOS26NormalizeToUkrainianWords() {
        // iOS 26 VoiceOver замінює крапки словом «крапка» ще до синтезатора
        // (доведено логом пристрою 2026-07-21).
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("10 крапка 07 крапка 2026"),
            "десяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Звіт здано 05 крапка 07 крапка 2026 вчасно."),
            "Звіт здано п'яте липня дві тисячі двадцять шостого року вчасно."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("01 крапка 01 крапка 2000"),
            "перше січня двохтисячного року"
        )
    }

    func testVerbalizedDotNonDatesStayUntouched() {
        // День 32 — невалідний: числа лишаються числами.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 32 крапка 07 крапка 2026."),
            "Дата 32 крапка 07 крапка 2026."
        )
        // Місяць 13 — невалідний.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("10 крапка 13 крапка 2026"),
            "10 крапка 13 крапка 2026"
        )
        // Версія «1 крапка 16.4»: лише одна «крапка» — датний шаблон не збігається,
        // рядок лишається без змін.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Версія 1 крапка 16.4."),
            "Версія 1 крапка 16.4."
        )
    }

    func testWeekdayAbbreviationsWithDatesNormalize() {
        // Формати з багрепорту (build 187): пт, 17.07.2026 / пт 17.07.2026 / пт17.07.2026 / Нд19.07.2026
        let friday = "п'ятниця, сімнадцяте липня дві тисячі двадцять шостого року"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments("пт, 17.07.2026"), friday)
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments("пт 17.07.2026"), friday)
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments("пт17.07.2026"), friday)
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Нд19.07.2026"),
            "неділя, дев'ятнадцяте липня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Вт23.06.2026"),
            "вівторок, двадцять третє червня дві тисячі двадцять шостого року"
        )
        // Та сама дата з озвученими крапками (iOS 26).
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("пт, 17 крапка 07 крапка 2026"),
            friday
        )
        // Невалідна дата: день тижня і числа лишаються як є.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("пт 32.07.2026"),
            "пт 32.07.2026"
        )
    }

    func testPlainTextPlusPhoneNumbersReadDigitByDigitInGroups() {
        // Баг (build 187): суцільний +380… читався мільйонами.
        // Групування суцільного номера: +38 067 344 91 61.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +380673449161.", phoneReadingMode: .digits),
            "Телефон плюс три вісім, нуль шість сім, три чотири чотири, дев'ять один, шість один."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +38 067 344 91 61.", phoneReadingMode: .digits),
            "Телефон плюс три вісім, нуль шість сім, три чотири чотири, дев'ять один, шість один."
        )
    }

    func testDatesAsWordsToggleOffKeepsDatesAsDigits() {
        // Перемикач «Читати дати словами» ВИМКНЕНО — дати лишаються цифрами.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("10.07.2026", datesAsWords: false),
            "10.07.2026"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Звіт здано 05 крапка 07 крапка 2026 вчасно.", datesAsWords: false),
            "Звіт здано 05 крапка 07 крапка 2026 вчасно."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("пт, 17.07.2026", datesAsWords: false),
            "пт, 17.07.2026"
        )
        // Телефони працюють НЕЗАЛЕЖНО від перемикача дат.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +38 067 344 91 61.", datesAsWords: false, phoneReadingMode: .digits),
            "Телефон плюс три вісім, нуль шість сім, три чотири чотири, дев'ять один, шість один."
        )
    }

    func testInvalidDatesAndVersionsAreNotNormalized() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 32.07.2026."),
            "Дата 32.07.2026."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 10.13.2026."),
            "Дата 10.13.2026."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 10.07.20261."),
            "Дата 10.07.20261."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Версія 1.16.4 і 1.18."),
            "Версія 1.16.4 і 1.18."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"Дата 32.07.<say-as interpret-as="telephone">2026</say-as>."#),
            "Дата 32.07.дві тисячі двадцять шість."
        )
    }

    func testTelephoneSayAsShortBlocksNormalizeAsNumbers() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">124685</say-as>"#),
            "сто двадцять чотири тисячі шістсот вісімдесят п'ять"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">1234567</say-as>"#),
            "один мільйон двісті тридцять чотири тисячі п'ятсот шістдесят сім"
        )
    }

    func testTelephoneSayAsSplitDecimalNormalizesAsFraction() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"Значення 0,<say-as interpret-as="telephone">365476</say-as>."#),
            "Значення нуль цілих триста шістдесят п'ять тисяч чотириста сімдесят шість мільйонних."
        )
    }

    func testTelephoneSayAsPhoneNumbersNormalizeDigitByDigit() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">+380501234567</say-as>"#, phoneReadingMode: .digits),
            "плюс три вісім, нуль п'ять нуль, один два три, чотири п'ять, шість сім"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">+380 50 123 45 67</say-as>"#, phoneReadingMode: .digits),
            "плюс три вісім нуль, п'ять нуль, один два три, чотири п'ять, шість сім"
        )
    }

    func testTelephoneSayAsDistinguishesGroupedMoneyFromPhones() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">30 018</say-as>"#),
            "тридцять тисяч вісімнадцять"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">10 000</say-as>"#),
            "десять тисяч"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">3 050</say-as>"#),
            "три тисячі п'ятдесят"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">30 018,00</say-as>"#),
            "тридцять тисяч вісімнадцять"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">30 018,50</say-as>"#),
            "тридцять тисяч вісімнадцять цілих п'ятдесят сотих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">1 234,05</say-as>"#),
            "одна тисяча двісті тридцять чотири цілих п'ять сотих"
        )
    }

    func testTelephoneSayAsUsesGroupsByDefaultAndDigitsOnRequest() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">067 344 91 61</say-as>"#),
            "нуль шістдесят сім, триста сорок чотири, дев'яносто один, шістдесят один"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">0 800 500 500</say-as>"#),
            "нуль, вісімсот, п'ятсот, п'ятсот"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">+380 97 148 98 92</say-as>"#),
            "плюс триста вісімдесят, дев'яносто сім, сто сорок вісім, дев'яносто вісім, дев'яносто два"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">1234 5678 9012 3456</say-as>"#),
            "один два три чотири, п'ять шість сім вісім, дев'ять нуль один два, три чотири п'ять шість"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">453449161</say-as>"#),
            "чотириста п'ятдесят три мільйони чотириста сорок дев'ять тисяч сто шістдесят один"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">+380 97 148 98 92</say-as>"#, phoneReadingMode: .digits),
            "плюс три вісім нуль, дев'ять сім, один чотири вісім, дев'ять вісім, дев'ять два"
        )
    }

    func testTelephoneSayAsDoesNotTreatArithmeticPlusAsPhonePrefix() {
        // Арифметичний плюс не робить число телефоном. Раніше «+» лишався
        // сирим і рушій його мовчки пропускав (аудит доступності, збірка 206) —
        // тепер він вимовляється словом «плюс».
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(#"<say-as interpret-as="telephone">10+ 453449161</say-as>"#),
            "10 плюс чотириста п'ятдесят три мільйони чотириста сорок дев'ять тисяч сто шістдесят один"
        )
    }

    func testPlainTextGroupedAmountsAndPhonesUseSharedClassification() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("На рахунку 30 118,90"),
            "На рахунку тридцять тисяч сто вісімнадцять цілих дев'яносто сотих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("На рахунку 30 118.90"),
            "На рахунку тридцять тисяч сто вісімнадцять цілих дев'яносто сотих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Зараховано +9 000.00"),
            "Зараховано плюс дев'ять тисяч"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Зняття -17 000"),
            "Зняття мінус сімнадцять тисяч"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("40 000, 3 050, 1 234 567"),
            "сорок тисяч, три тисячі п'ятдесят, один мільйон двісті тридцять чотири тисячі п'ятсот шістдесят сім"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("40\u{00A0}000"),
            "сорок тисяч"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +380 97 148 98 92"),
            "Телефон плюс триста вісімдесят, дев'яносто сім, сто сорок вісім, дев'яносто вісім, дев'яносто два"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("067 344 91 61"),
            "нуль шістдесят сім, триста сорок чотири, дев'яносто один, шістдесят один"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("17.07.2026"),
            "сімнадцяте липня дві тисячі двадцять шостого року"
        )
    }

    func testPhoneProcessingToggleLeavesTelephoneSayAsToSystem() {
        let input = #"<say-as interpret-as="telephone">+380 97 148 98 92</say-as>"#
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(input, phoneProcessing: false),
            input
        )
    }

    // Рішення 28.09.2026: коса риска між числами читається НАЗВОЮ ДРОБУ
    // («одна друга»), а не «один дріб два» — так каже людина і так учать у школі.
    func testSlashFractionsAreSpokenAsFractionNames() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дроби 3/5, 9/10, 15/32."),
            "Дроби три п'ятих, дев'ять десятих, п'ятнадцять тридцять других."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Половина 1/2 і третина 1/3."),
            "Половина одна друга і третина одна третя."
        )
    }

    // Знаменник від 100 механізм назв не знає — лишається старе читання «дріб».
    func testSlashFractionsWithBigDenominatorKeepDrib() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Сторінка 100/200."),
            "Сторінка сто дріб двісті."
        )
    }

    // Вимикач «Читати дроби словами» вимкнено — поведінка як до правки.
    func testSlashFractionsToggleOffKeepsDrib() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Половина 1/2.", slashFractionsAsWords: false),
            "Половина один дріб два."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дроби 3/5.", slashFractionsAsWords: false),
            "Дроби три дріб п'ять."
        )
    }

    // Нуль попереду — це дата або код, а не дріб (рішення 28.09.2026).
    func testLeadingZeroIsNotTreatedAsFraction() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 03/11."),
            "Дата 03/11."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 3/04."),
            "Дата 3/04."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 01/12."),
            "Дата 01/12."
        )
        // Справжній дріб без нуля попереду працює як раніше.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дріб 3/4."),
            "Дріб три четвертих."
        )
    }

    // ДВІ І БІЛЬШЕ косих рисок — це вже не дріб (адреса, дата, посилання).
    // Правило не застосовується взагалі, текст лишається як є.
    func testTwoSlashesAreNotTreatedAsFraction() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Адреса 12/3/4."),
            "Адреса 12/3/4."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 3/11/2026."),
            "Дата 3/11/2026."
        )
    }

    // MARK: - збірка 240: те, що VoiceOver вимовив за нас (замір 29.09.2026)
    //
    // На iPhone 12 / iOS 26.6.1 при увімкненій пунктуації «1/2» доходить до нас
    // як «1 скісна риска 2», а «45 хв.» — як «45 Хвылын» (VoiceOver розгорнув
    // сам, російськими літерами). Ми повертаємо вихідний запис, тому всі старі
    // захисти мусять діяти так само, як на звичайному знаку.

    func testSpokenSlashBetweenDigitsIsReadAsFraction() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дроби: 1 скісна риска 2, 3 скісна риска 4."),
            "Дроби: одна друга, три четвертих."
        )
    }

    func testSpokenSlashKeepsEveryOldFractionGuard() {
        // Нуль попереду — дата, а не дріб.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Дата 03 скісна риска 11."),
            "Дата 03/11."
        )
        // Дві риски — не дріб: обидві мають повернутись, інакше захист осліпне.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Адреса 12 скісна риска 3 скісна риска 4."),
            "Адреса 12/3/4."
        )
        // Вимикач дробів вимкнено — читання як до правки 238.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Половина 1 скісна риска 2.", slashFractionsAsWords: false),
            "Половина один дріб два."
        )
        // Знаменник від 100 назв не має — лишається «дріб».
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Сторінка 100 скісна риска 200."),
            "Сторінка сто дріб двісті."
        )
    }

    func testSpokenSlashOutsideDigitsIsLeftAlone() {
        // Слова без цифр — це просто слова, знака тут не було.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Це скісна риска, а не дріб."),
            "Це скісна риска, а не дріб."
        )
        // «\» VoiceOver називає «зворотна скісна риска» — дробом це не стає.
        let backslash = RHVoiceApostropheNormalizer.normalizeInTextSegments("Шлях 1 зворотна скісна риска 2.")
        XCTAssertFalse(backslash.contains("одна друга"))
        XCTAssertFalse(backslash.contains("/"))
    }

    func testVoiceOverSpokenMinutesExpandWithGrammar() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Залишилося 45 Хвылын."),
            "Залишилося сорок п'ять хвилин."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Ще 1 Хвылын."),
            "Ще одна хвилина."
        )
    }

    func testVoiceOverSpokenMinutesWithAbbreviationsOffStayAWord() {
        // Розгортати нема кому, але лишати «Хвылын» не можна — це не слово.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Залишилося 45 Хвылын", abbreviationsAsWords: false),
            "Залишилося 45 хвилин"
        )
    }

    func testVoiceOverSpokenMinutesWithoutNumberAreJustSpelledRight() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Лишилось кілька Хвылын тому."),
            "Лишилось кілька хвилин тому."
        )
    }

    func testMixedSlashFractionsNormalizeToUkrainianFractionWords() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Мішані: 2 цілих 4/7; 10 цілих 11/12; 154 цілих 1/3."),
            "Мішані: дві цілих чотири сьомих; десять цілих одинадцять дванадцятих; сто п'ятдесят чотири цілих одна третя."
        )
    }

    // MARK: - build 190, фікс 1: скорочені текстові місяці (екран блокування)

    func testAbbreviatedTextMonthDatesNormalizeToUkrainianWords() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("чт 23 лип."),
            "четвер, двадцять третє липня"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("23 лип."),
            "двадцять третє липня"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("чт, 23 лип."),
            "четвер, двадцять третє липня"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("23 лип. 2026"),
            "двадцять третє липня дві тисячі двадцять шостого року"
        )
        // 08.10.2026: слово «року» вже стоїть у тексті — не дублювати (замір на Маці).
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("8 жовтня 2026 року"),
            "восьме жовтня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("07.10.2026 року"),
            "сьоме жовтня дві тисячі двадцять шостого року"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("8 жовтня 2026 р. відбулося"),
            "восьме жовтня дві тисячі двадцять шостого року відбулося"
        )
        // Повна назва місяця в родовому відмінку теж приймається.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("23 липня 2026"),
            "двадцять третє липня дві тисячі двадцять шостого року"
        )
        // Невалідний день — не чіпати.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("32 лип."),
            "32 лип."
        )
        // Перемикач «Читати дати словами» вимкнено — лишається як є.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("чт 23 лип.", datesAsWords: false),
            "чт 23 лип."
        )
    }

    // MARK: - build 190, фікс 2: час ГГ:ХХ словами

    func testTimeHHMMNormalizesToUkrainianWords() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("17:01"),
            "сімнадцята година одна хвилина"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("09:00"),
            "дев'ята година рівно"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("17:05"),
            "сімнадцята година п'ять хвилин"
        )
        // Рішення 28.09.2026: нульова година -> «нуль годин».
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("00:22"),
            "нуль годин двадцять дві хвилини"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("00:00"),
            "нуль годин рівно"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("00:30"),
            "нуль годин тридцять хвилин"
        )
    }

    // ЗАМІР 08.09.2026: VoiceOver віддає «6вересня р.о21:23» — прийменник
    // злипається з цифрами, і правило часу мовчало.
    func testGluedPrepositionBeforeTimeIsStillRecognised() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("ієї, 6вересня р.о21:23, Надіслано"),
            "ієї, шосте вересня о двадцять першій двадцять три, Надіслано"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("5червня р.о10:43"),
            "п'яте червня о десятій сорок три"
        )
        // «о» всередині слова не відривається: це не прийменник.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("було21:23"),
            "було21:23"
        )
    }

    // Скарга: «тривалість 1:05» читалась як «перша година п'ять хвилин».
    func testDurationIsNotReadAsTime() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Тривалість 1:05"),
            "Тривалість 1:05"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Тривалість: 1:05"),
            "Тривалість: 1:05"
        )
        // Звичайний час поруч зі словом про нараду читається як раніше.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Нарада 14:30"),
            "Нарада чотирнадцята година тридцять хвилин"
        )
    }

    // Скарга про вай-фай: ключ був лише «Wi-Fi», а звірка латиниці
    // регістрозалежна, тому «WiFi» і «WI-FI» не знаходились.
    func testWiFiSpellingVariantsApply() {
        for spelling in ["Wi-Fi", "WiFi", "WIFI", "wifi", "WI-FI", "Wi-fi"] {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeInTextSegments(
                    "Мережа \(spelling) активна",
                    abbreviationDictionaryEntries: AbbreviationDictionary.matchableBundledEntries
                ),
                "Мережа вай-фай активна",
                "не спрацювало написання \(spelling)"
            )
        }
    }

    func testTimeLikeRatiosWithNonTwoDigitMinutesAreNotTouched() {
        // «3:1» — рахунок, а не час: хвилини мають бути рівно 2 цифри.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Рахунок 3:1."),
            "Рахунок 3:1."
        )
    }

    func testUkrainianTimeUnitAbbreviationsExpandWithGrammar() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Залишилася 1 хв. Ще 2 год і 30 сек."),
            "Залишилася одна хвилина. Ще дві години і тридцять секунд."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("5 хв", abbreviationsAsWords: false),
            "5 хв"
        )
    }

    // MARK: - build 190, фікс 3: латинські абревіатури по буквах

    func testLatinAllCapsAbbreviationsWrapInCharacterSayAs() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Увімкни VPN."),
            "Увімкни ве пе ен."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Мережа LTE недоступна."),
            "Мережа ел те е недоступна."
        )
    }

    // Раніше римські числа лишалися сирими, і рушій читав «III» як «айіі»
    // (аудит доступності, збірка 206) — тепер вони стають числівниками.
    func testRomanNumeralsAreSpokenAsNumbers() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Розділ III готовий."),
            "Розділ три готовий."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Століття XIV"),
            "Століття чотирнадцять"
        )
        // Некоректний набір римських літер не «читаємо» і не диктуємо по буквах.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Код VVX тут."),
            "Код VVX тут."
        )
    }

    // 08.12.2026: рушій переводить слово в малі літери до англійського розбору,
    // і ціле «iMessage» звучить «аймеадж», «AppleVis» — «ельвіс» (замір приладом
    // і рушієм NVDA). Розрізані частини рушій знає.
    func testCamelCaseLatinWordsAreSplitAtCapitals() {
        let split: [(String, String)] = [
            ("Надіслати в iMessage.", "Надіслати в i Message."),
            ("Форум AppleVis для незрячих", "Форум Apple Vis для незрячих"),
            ("WhatsApp, GitHub і FaceTime", "Whats App, Git Hub і Face Time"),
            ("Купив iPhone-а", "Купив i Phone-а"),
            ("ChatGPT", #"Chat <say-as interpret-as="characters">GPT</say-as>"#),
        ]
        for (input, expected) in split {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), expected, "вхід: \(input)")
        }
        let untouched = [
            "iOS", "macOS", "iPadOS", "DeepL", "PhD", "McDonald", "mAh", "kHz", "RHVoice",
            "www.YouTube.com", "user@iCloud.com", "#ThankYou", "iOS26", "Привіт, світе.",
            "1013 hPa і 101 kPa", "NaCl", "MHz",
        ]
        for input in untouched {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), input, "вхід: \(input)")
        }
        // Словник замін іде раніше і лишається головним.
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments("WiFi"), "вай-фай")
        // Частини розрізаного слова теж проходять словник.
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments("HomeWiFi"), "Home вай-фай")
        // Усередині <say-as> слово не ріжемо.
        let spelled = #"<speak><say-as interpret-as="characters">iPhone</say-as></speak>"#
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(spelled), spelled)
    }

    func testLatinAbbreviationsWithDigitsAreNotTouched() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Стандарт 4G і iOS26 тут."),
            "Стандарт 4G і iOS26 тут."
        )
    }

    // MARK: - build 205: abbreviation replacement dictionary

    func testAbbreviationDictionaryExpandsWholeWordsAfterStructuredValues() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("ср. вт, LTE VPN"),
            "середа. вівторок, ел те е ве пе ен"
        )
        // This textual date was already consumed by the date pass before the
        // dictionary sees the short month token.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("23 лип."),
            "двадцять третє липня"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("vpnclient LTE"),
            "vpnclient ел те е"
        )
    }

    func testAbbreviationDictionaryUserEntryOverridesBundledEntry() {
        let entries = AbbreviationDictionary.mergedEntries(userEntries: [
            AbbreviationDictionaryEntry(abbreviation: "ср", replacement: "середа користувача")
        ])
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("ср", abbreviationDictionaryEntries: entries),
            "середа користувача"
        )
    }

    func testAbbreviationDictionaryUsesNaturalUkrainianWiFiPronunciation() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Підключено Wi-Fi"),
            "Підключено вай-фай"
        )
    }

    func testAbbreviationDictionaryCanBeDisabled() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("ср LTE", abbreviationDictionaryEnabled: false),
            #"ср <say-as interpret-as="characters">LTE</say-as>"#
        )
    }

    func testUnreadableAbbreviationDictionaryFallsBackToBundledEntries() {
        XCTAssertEqual(AbbreviationDictionary.entries(from: Data([0xFF])), .failure(.unreadableFile))
        XCTAssertTrue(AbbreviationDictionary.mergedEntries(userEntries: []).contains {
            $0.abbreviation == "ср" && $0.replacement == "середа"
        })
    }

    func testAbbreviationDictionaryExportAndImportDoNotDuplicateEntries() throws {
        let original = [
            AbbreviationDictionaryEntry(abbreviation: "БПЛА", replacement: "безпілотний літальний апарат"),
            AbbreviationDictionaryEntry(abbreviation: "ОСББ", replacement: "об'єднання співвласників")
        ]
        let url = try AbbreviationDictionary.makeExportFile(entries: original, now: Date(timeIntervalSince1970: 0))
        defer { try? FileManager.default.removeItem(at: url) }
        let preview = try AbbreviationDictionary.importPreview(from: Data(contentsOf: url)).get()
        let result = AbbreviationDictionary.applyImport(preview, to: original, mode: .add)
        XCTAssertEqual(result.entries, original)
        XCTAssertEqual(result.summary.added, 0)
        XCTAssertEqual(result.summary.updated, 2)
    }

    func testAbbreviationDictionaryImportAddUpdatesAndReplaceRemovesOldEntries() {
        let existing = [
            AbbreviationDictionaryEntry(abbreviation: "БПЛА", replacement: "старе"),
            AbbreviationDictionaryEntry(abbreviation: "ОСББ", replacement: "старе ОСББ")
        ]
        let preview = AbbreviationDictionaryImportPreview(entries: [
            AbbreviationDictionaryEntry(abbreviation: "БПЛА", replacement: "нове"),
            AbbreviationDictionaryEntry(abbreviation: "ЄС", replacement: "Європейський Союз")
        ], skippedLines: 0)
        let added = AbbreviationDictionary.applyImport(preview, to: existing, mode: .add)
        XCTAssertEqual(added.entries.count, 3)
        XCTAssertEqual(added.summary, AbbreviationDictionaryImportSummary(added: 1, updated: 1, skipped: 0))
        XCTAssertTrue(added.entries.contains { $0.abbreviation == "ОСББ" })

        let replaced = AbbreviationDictionary.applyImport(preview, to: existing, mode: .replace)
        XCTAssertEqual(replaced.entries, preview.entries)
        XCTAssertEqual(replaced.summary, AbbreviationDictionaryImportSummary(added: 2, updated: 0, skipped: 0))
    }

    func testAbbreviationDictionaryImportCountsBadLinesAndRejectsEmptyFile() {
        let data = Data("БПЛА = безпілотний\nнекоректний\n= порожній ключ\nЄС = \nЄС => Європейський Союз\n".utf8)
        let preview = try? AbbreviationDictionary.importPreview(from: data).get()
        XCTAssertEqual(preview?.entries.count, 2)
        XCTAssertEqual(preview?.skippedLines, 3)
        if case let .failure(error) = AbbreviationDictionary.importPreview(from: Data()) {
            XCTAssertEqual(error, .emptyImport)
        } else {
            XCTFail("Порожній файл має бути відхилений")
        }
    }

    func testAbbreviationDictionaryMatcherKeepsTypingPathFastWithHundredEntries() {
        let entries = (0..<100).map {
            AbbreviationDictionaryEntry(abbreviation: "ТЕСТ\($0)", replacement: "заміна \($0)")
        }
        let matcher = AbbreviationDictionaryMatcher(entries: entries)
        let start = Date()
        for _ in 0..<1_000 {
            XCTAssertEqual(matcher.replace(in: "а") { _, _, _ in true }, "а")
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.25, "Один символ не повинен будувати регулярні вирази словника")
    }

    func testAbbreviationDictionaryLongerKeyWinsOverShorterKey() {
        let entries = [
            AbbreviationDictionaryEntry(abbreviation: "USB", replacement: "коротке"),
            AbbreviationDictionaryEntry(abbreviation: "USB-C", replacement: "довге")
        ]
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("USB-C", abbreviationDictionaryEntries: entries),
            "довге"
        )
    }

    // MARK: - build 197: never invent a missing phone prefix

    func testPhoneNumbersStartingWith380KeepOnlyExplicitPlus() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон 380671234567."),
            "Телефон тридцять вісім, нуль шістдесят сім, сто двадцять три, сорок п'ять, шістдесят сім."
        )
        // Явний плюс вимовляється рівно один раз.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +380671234567."),
            "Телефон плюс тридцять вісім, нуль шістдесят сім, сто двадцять три, сорок п'ять, шістдесят сім."
        )
        // Навіть некоректно подвоєний знак не створює два «плюс» у вимові.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон ++380671234567."),
            "Телефон плюс тридцять вісім, нуль шістдесят сім, сто двадцять три, сорок п'ять, шістдесят сім."
        )
    }

    // MARK: - Фікси за аудитом доступності (збірка 206, 01.08.2026)

    func testStandalonePlusBeforeNumberIsSpoken() {
        // Пункт 15: «Зараховано +9 000.00» — плюс губився.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Зараховано +9 000.00"),
            "Зараховано плюс дев'ять тисяч"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("2+2"),
            "2 плюс 2"
        )
    }

    func testMinusBeforeAmountIsSpoken() {
        // Пункт 16: «Зняття -17 000» — мінус мовчав.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Зняття -17 000"),
            "Зняття мінус сімнадцять тисяч"
        )
        // Юнікодний мінус U+2212 і коротке тире — та сама вимова.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Зняття \u{2212}17 000"),
            "Зняття мінус сімнадцять тисяч"
        )
        // Діапазон не є мінусом: перед знаком стоїть цифра.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("10-15"),
            "10-15"
        )
    }

    func testPercentSignsAreSpoken() {
        // Пункт 28: знак відсотка не відтворювався.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("15%"),
            "15 відсотків"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("1%"),
            "1 відсоток"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("22%"),
            "22 відсотки"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("2,5%"),
            "дві цілих п'ять десятих відсотка"
        )
    }

    func testDottedGroupedAmountReadsAsDecimal() {
        // Пункт 14: сума «30 118.90» з крапкою розвалювалась на два числа.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("30 118.90"),
            "тридцять тисяч сто вісімнадцять цілих дев'яносто сотих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("30 118,90"),
            "тридцять тисяч сто вісімнадцять цілих дев'яносто сотих"
        )
    }

    func testVerbalizedDotAmountsFromIOS() {
        // iOS проговорює крапку словом ще до синтезатора (доведено для дат
        // логом 2026-07-21) — суми приходять як «30 118 крапка 90».
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("30 118 крапка 90"),
            "тридцять тисяч сто вісімнадцять цілих дев'яносто сотих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Зараховано +9 000 крапка 00"),
            "Зараховано плюс дев'ять тисяч"
        )
        // Версії не чіпаємо: без тисячного розділювача правило не діє.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Версія 1 крапка 18"),
            "Версія 1 крапка 18"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("1 крапка 16 крапка 4"),
            "1 крапка 16 крапка 4"
        )
    }

    func testVulgarFractionSymbolsAreSpoken() {
        // Пункт 27: «Нотатки» автозаміною перетворюють 1/2 на «½»,
        // і коса риска «зникала».
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("½"),
            "одна друга"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("¾"),
            "три четвертих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("1½"),
            "1 і одна друга"
        )
    }

    func testAsciiSimpleFractionsStillWork() {
        // Після рішення 28.09.2026 читаємо назвою дробу, а не по знаках.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("1/2, 3/4"),
            "одна друга, три четвертих"
        )
    }

    func testBareSecondsExpandOnlyInClockContext() {
        // Пункти 22–23: «01 год 15 хв 5 с» — голе «с» лишалося нерозгорнутим.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("01 год 15 хв 5 с"),
            "одна година п'ятнадцять хвилин п'ять секунд"
        )
        // Без «хв»/«год» поруч «с.» може бути «село» чи «сторінка» — не чіпаємо.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Їхали через 5 с. Іванівка"),
            "Їхали через 5 с. Іванівка"
        )
    }

    func testWiFiBundledDictionaryEntryApplies() {
        // Пункт 24 аудиту: Wi-Fi має читатися «вай-фай» через базовий словник.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments(
                "Мережа Wi-Fi активна",
                abbreviationDictionaryEntries: AbbreviationDictionary.bundledEntries
            ),
            "Мережа вай-фай активна"
        )
    }

    // MARK: - Стражі (18.08.2026)

    func testVerbalizedDotAmountWithNarrowNoBreakSpace() {
        // Банки і iOS групують розряди нерозривними пробілами (U+202F, U+00A0):
        // саме ця форма приходить із Приват24, а не ASCII-пробіл.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("30\u{202F}118 крапка 90"),
            "тридцять тисяч сто вісімнадцять цілих дев'яносто сотих"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("9\u{00A0}000 крапка 00"),
            "дев'ять тисяч"
        )
    }

    func testDashBeforePriceIsNotMinus() {
        // Тире-зв'язка перед сумою — НЕ від'ємне число: знак мінуса мусить
        // прилягати до цифри.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Ціна — 250 грн"),
            "Ціна — 250 гривень"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("10 - 15 хвилин"),
            "10 - 15 хвилин"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("- 5 пунктів"),
            "- 5 пунктів"
        )
    }

    func testRomanLookalikeAbbreviationsStayUntouched() {
        // XL, CV, CD — формально римські числа, але в житті це розмір одягу,
        // резюме і диск. Лишаємо сирими, як було.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Розмір XL підійшов."),
            "Розмір XL підійшов."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Надішліть CV сюди."),
            "Надішліть CV сюди."
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Диск CD старий."),
            "Диск CD старий."
        )
    }

    // --- Форми, у яких iOS вiддає знак СЛОВОМ (замiр 24.08.2026) ---
    // При увiмкненiй деталiзацiї пунктуацiї система пiдставляє слово замiсть знака:
    // «%» → «вiдсоток» (ЗАВЖДИ однина), «:» → «двокрапка». Правила мусять розумiти
    // обидвi форми, бо налаштування користувача ми не контролюємо i виміряти
    // на чужих пристроях не можемо.

    func testVerbalizedPercentGetsCorrectNounForm() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("15 відсоток"),
            "15 відсотків"
        )
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("22 відсоток"),
            "22 відсотки"
        )
        // Число, для якого однина ВIРНА — рядок не змiнюється.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("1 відсоток"),
            "1 відсоток"
        )
    }

    func testVerbalizedPercentDoesNotTouchAdjectives() {
        // «вiдсотковий» — не одиниця вимiру, чiпати не можна.
        let input = "5 відсоткових пунктів"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), input)
    }

    func testVerbalizedColonReadsAsTime() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("14 двокрапка 30"),
            "чотирнадцята година тридцять хвилин"
        )
    }

    func testVerbalizedColonDoesNotTurnScoreIntoTime() {
        // Рахунок «3 двокрапка 1»: хвилини мусять бути РIВНО двi цифри,
        // тому це НЕ час i чiпати його не можна.
        let input = "3 двокрапка 1"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), input)
    }


    // MARK: - Letter «і» announced by its Unicode name (measured 2026-09-06)

    func testMeasuredLetterINameRequestBecomesTheLetterItself() {
        // Рядок ЗНЯТИЙ з живого iPhone 12 / iOS 26.6.1, збірка 226, журнал
        // cap26_2026-09-06.txt. Остання буква у назві — ЛАТИНСЬКА i (U+0069),
        // саме через неї на слух було «ай» у кінці фрази.
        let measured = "<speak><lang xml:lang=\"uk\"><prosody rate=\"400.0%\"> білорусько-українська \u{0069} </prosody></lang></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured), "і")
    }

    func testLetterINameIsNormalizedRegardlessOfLetterVariantAndWordOrder() {
        let variants = [
            "білорусько-українська \u{0069}",
            "білорусько-українська \u{0456}",
            "українсько-білоруська \u{0069}",
            "українсько-білоруська \u{0456}",
            "  Білорусько-Українська   \u{0069}  "
        ]
        for variant in variants {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(variant),
                "і",
                "не спрацювало на варіанті: \(variant)"
            )
        }
    }

    func testOtherLettersAreLeftAloneByDecision() {
        // ВАЖЛИВО, чому саме NIL. Правило чіпає лише цілі запити-назви букв, що
        // збігаються з таблицею (зараз «і» і «є»). Звичайний текст із самими
        // буквами не є такою назвою і має лишатися недоторканим.
        for text in ["<speak>Їжак</speak>", "<speak>Євген</speak>", "<speak>ї</speak>", "<speak>є</speak>"] {
            XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(text))
        }
    }

    // MARK: - Letter «є» announced by iOS's wrong letter name (measured 2026-09-06)

    func testMeasuredLetterENameRequestBecomesTheLetterItself() {
        // Рядок ЗНЯТИЙ з живого iPhone / iOS, журнал cap26_2026-09-06.txt: при
        // читанні по буквах «є» iOS називає ЧУЖУ кириличну літеру «ї»
        // (U+0457), через що замість «йе» чується «йи».
        let measured = "<speak><lang xml:lang=\"uk\"><prosody rate=\"400.0%\"> українська ї </prosody></lang></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured, iosLetterTable: true), "є")
    }

    func testLetterENameIsNormalizedRegardlessOfWordingAndWordOrder() {
        // «українська ї» — виміряна форма. «українська є» — правильне
        // формулювання, на випадок якщо Apple виправить свою локалізацію.
        // Обидва порядки слів покриті так само, як і для «і» вище.
        let variants = [
            "українська ї",
            "ї українська",
            "українська є",
            "є українська",
            "  Українська   Ї  "
        ]
        for variant in variants {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(variant, iosLetterTable: true),
                "є",
                "не спрацювало на варіанті: \(variant)"
            )
        }
    }

    func testRealLetterYiRequestIsNotTouched() {
        // Справжня буква «ї» приходить як « yi » (дві ЛАТИНСЬКІ літери) і вже
        // звучить правильно — цього правила вона торкатися не повинна.
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(" yi "))
    }

    func testOrdinaryTextWithLetterEWordsIsNotReplaced() {
        // Сторож: слова «українська» і «ї» посеред звичайного речення не є
        // цілим запитом-назвою букви і не повинні замінюватися.
        let ordinary = [
            "це українська ї та ще щось",
            "Мова українська, ї не єдина буква"
        ]
        for text in ordinary {
            XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(text))
        }
    }

    func testInvisibleFormattingCharactersDoNotDefeatTheLetterERule() {
        let withLRM = "\u{200E} українська ї\u{200E} "
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(withLRM, iosLetterTable: true), "є")
    }

    func testTrailingPunctuationDoesNotDefeatTheLetterERule() {
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest("українська ї.", iosLetterTable: true), "є")
    }

    // MARK: - Letter «ґ» announced by its Unicode name (measured 2026-09-14)

    func testMeasuredSmallGheWithUpturnNameRequestBecomesTheLetterItself() {
        // Рядок ЗНЯТИЙ з живого iPhone 12 / iOS 26.6.1, збірка 230, журнал
        // /tmp/cap_g_2026-09-14_0957.txt. iOS шле не саму літеру, а її
        // юнікодну назву, перекладену наполовину: латинське «ghe» + «піднесення».
        // На слух підтверджено: звучить «г піднесення».
        let measured = "<speak><lang xml:lang=\"uk\"><prosody pitch=\"-10.000004%\" rate=\"190.00002%\"> ghe, піднесення </prosody></lang></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured), "тверде ґе")
    }

    func testGheNameIsNormalizedRegardlessOfCommaAndWordOrder() {
        let variants = [
            "ghe, піднесення",
            "ghe піднесення",
            "піднесення, ghe",
            "піднесення ghe",
            "ге, піднесення",
            "  GHE,   Піднесення  "
        ]
        for variant in variants {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(variant),
                "тверде ґе",
                "не спрацювало на варіанті: \(variant)"
            )
        }
    }

    func testCapitalGheGetsTheDistinctName() {
        // 14.09 велику «Ґ» лишали як є. 08.10.2026 на Маці: «ґ» на слух
        // не відрізнити від «г» — тепер і велика звучить «тверде ґе».
        let capital = "<speak><lang xml:lang=\"uk\">Велика <say-as interpret-as=\"characters\">ґ</say-as></lang></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(capital), "Велика тверде ґе")
        let macCapital = "<speak><prosody rate=\"160.00002%\"><lang xml:lang=\"uk\"><voice name=\"\">прописная  <say-as interpret-as=\"characters\">ґ</say-as><break time=\"60.0ms\"/></voice></lang></prosody></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(macCapital), "Прописная тверде ґе")
    }

    // MARK: - ВЕЛИКІ літери і російська таблиця VoiceOver (заміри 18.09.2026)

    func testMeasuredCapitalLettersOnIOS27KeepTheMarkerAndFixTheDescription() {
        // Рядки ЗНЯТІ з живого iPhone 17 / iOS 27.2, збірка 232, журнал
        // /tmp/caps27b.txt на Маці. При увімкненому вводі ВЕЛИКИМИ iOS ставить
        // перед описом слово «Велика», через що звірка цілого рядка не
        // спрацьовувала і буква читалась дослівно (18.09).
        let cases = [
            ("<speak><lang xml:lang=\"uk-UA\">Велика   білорусько-українська i </lang></speak>", "Велика і"),
            ("<speak><lang xml:lang=\"uk-UA\">Велика   українська ї </lang></speak>", "Велика є"),
            ("<speak><lang xml:lang=\"uk-UA\">Велика   ghe, піднесення </lang></speak>", "Велика тверде ґе")
        ]
        for (measured, expected) in cases {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured, iosLetterTable: true),
                expected,
                "не спрацювало на заміреному рядку: \(measured)"
            )
        }
    }

    func testMeasuredCapitalYiIsLeftAloneBecauseItAlreadySoundsRight() {
        // « yi » навмисно НЕ в таблиці (рішення 08.09: справжня «ї» звучить
        // правильно). З приставкою «Велика» поведінка має лишитись тією ж.
        let measured = "<speak><lang xml:lang=\"uk-UA\">Велика   yi </lang></speak>"
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured))
    }

    // MARK: - macOS: англійські назви Unicode (замір на Маці 08.10.2026)

    func testMeasuredMacModifierLetterApostropheNameIsSpokenAsApostrophe() {
        // Рядки ЗНЯТІ з Мака 08.10.2026 (macOS 26.6.2, 1.0.2): перехід по
        // літерах через український апостроф, VoiceOver слав англійську назву.
        let plain = "<speak><prosody rate=\"160.00002%\"><lang xml:lang=\"uk\"><voice name=\"\">modifier letter apostrophe</voice></lang></prosody></speak>"
        let lowered = "<speak><prosody rate=\"160.00002%\"><lang xml:lang=\"uk\"><voice name=\"\"><prosody pitch=\"-40.0%\">modifier letter apostrophe</prosody></voice></lang></prosody></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest(plain), "апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest(lowered), "апостроф")
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("right single quotation mark"), "правий апостроф")
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneApostropheRequest("modifier letter apostrophe is here"))
    }


    func testMeasuredMacEnglishUnicodeLetterNamesBecomeTheLetter() {
        // Рядки ЗНЯТІ з MacBook Pro / macOS 26.6.2, збірка 1.0.2, TextEdit,
        // стрілка вправо по літерах (`copilot/mac_probe_2026-10-08/chars.txt`).
        let wrap = { (t: String) in "<speak><prosody pitch=\"+0.0%\" rate=\"160.00002%\" volume=\"+0.0dB\"><lang xml:lang=\"uk\"><voice name=\"\">\(t)</voice></lang></prosody></speak>" }
        let cases = [
            (wrap("cyrillic small letter ghe with upturn"), "ґ"),
            (wrap("cyrillic small letter ukrainian ie"), "є"),
            (wrap("cyrillic small letter byelorussian-ukrainian i"), "і"),
            (wrap("cyrillic small letter byelorussian-ukrainian icombining diaeresis"), "ї"),
            (wrap("прописная  cyrillic capital letter byelorussian-ukrainian i<break time=\"60.0ms\"/>"), "Прописная і")
        ]
        for (measured, expected) in cases {
            let result = RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured)
            XCTAssertNotNil(result, "не спрацювало на заміреному рядку: \(measured)")
            XCTAssertTrue(result?.contains(expected) == true, "\(measured) → \(String(describing: result))")
            XCTAssertFalse(result?.lowercased().contains("cyrillic") == true, "англійська назва лишилась: \(String(describing: result))")
        }
    }

    func testMacCapitalLetterInSayAsIsLeftAlone() {
        // Великі Ґ, Є, Ї на Маці приходять справжньою літерою в say-as — не чіпати.
        let capital = "<speak><prosody rate=\"160.00002%\"><lang xml:lang=\"uk\"><voice name=\"\">прописная  <say-as interpret-as=\"characters\">є</say-as><break time=\"60.0ms\"/></voice></lang></prosody></speak>"
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(capital))
    }

    func testOrdinaryEnglishSentenceIsNotTreatedAsLetterName() {
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest("cyrillic small letter ghe with upturn is a letter"))
    }

    func testMeasuredRussianVoiceOverTableIsUnderstood() {
        // Рядки ЗНЯТІ з живого iPhone 12 / iOS 26.6.1, збірка 232, журнал
        // /tmp/caps_letters_2026-09-18.txt: VoiceOver відповідав із РОСІЙСЬКОЇ
        // таблиці (localization: ru), і український голос читав ці слова
        // дослівно.
        let cases = [
            (" белорусская и украинская i ", "і"),
            ("Прописная украинская йе", "Прописная є"),
            ("Прописная йи", "Прописная ї"),
            ("Прописная гэ с подъемом", "Прописная тверде ґе"),
            ("Прописная гэ с подъёмом", "Прописная тверде ґе")
        ]
        for (measured, expected) in cases {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(measured),
                expected,
                "не спрацювало на заміреному рядку: \(measured)"
            )
        }
    }

    func testOrdinaryTextStartingWithTheMarkerWordIsNotReplaced() {
        // Сторож: «велика»/«прописная» — звичайні слова. Приставка має
        // працювати ЛИШЕ разом із відомою назвою букви.
        let ordinary = [
            "велика країна",
            "велика і сильна держава",
            "прописная истина",
            "велика ",
            "заглавная буква в начале предложения"
        ]
        for text in ordinary {
            XCTAssertNil(
                RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(text),
                "хибне спрацювання на: \(text)"
            )
        }
    }

    func testOrdinaryUkrainianTextWithTheWordPidnesennyaIsNotReplaced() {
        // Сторож: «піднесення» — звичайне українське слово. Правило має ловити
        // лише цілий запит-назву букви, а не будь-яку згадку слова.
        let ordinary = [
            "піднесення духу",
            "економічне піднесення країни",
            "це піднесення, а не спад"
        ]
        for text in ordinary {
            XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(text))
        }
    }

    func testWordsContainingGheAreNotTouched() {
        // Слова з «ґ» усередині 14.09 звучали правильно — суцільне читання
        // не ламається. Правило не повинно в них лізти.
        for text in ["<speak>ґанок,</speak>", "<speak>ґудзик,</speak>", "<speak>ґрунт</speak>", "<speak>дзиґа</speak>"] {
            XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(text))
        }
    }

    func testInvisibleFormattingCharactersDoNotDefeatTheRule() {
        // U+200E (LRM) реально трапляється всередині рядків VoiceOver на iOS 27.
        // Він не належить до пробільних, тож без окремого зняття правило б
        // мовчки промахнулося.
        let withLRM = "\u{200E} білорусько-українська \u{0069}\u{200E} "
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(withLRM), "і")
    }

    func testTrailingPunctuationDoesNotDefeatTheRule() {
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest("білорусько-українська \u{0069}."), "і")
    }

    func testOrdinaryTextWithTheSameWordsIsNotReplaced() {
        // Сторож: правило спрацьовує ЛИШЕ на цілому запиті, що складається саме
        // з назви букви, і не чіпає звичайну мову.
        let ordinary = [
            "білорусько-українська співпраця",
            "це білорусько-українська i ще щось",
            "Мова білорусько-українська"
        ]
        for text in ordinary {
            XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(text))
        }
    }

    func testEmptyRequestIsNotTouched() {
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest("<speak></speak>"))
    }

    // MARK: - iOS 26 vs iOS 27 letter-name shapes (measured 2026-09-08)
    //
    // iOS 26 sends the letter-name phrase as ONE text run — see
    // cap_letters_2026-09-08_ios26.txt. iOS 27 sends the SAME
    // phrase as THREE separate `<s>` sentences (name, pause, alphabet word) —
    // see the iOS 27 capture (замір на Mac, 08.09.2026).
    // Both forms below are copied verbatim from those captures.

    func testIOS26CaptureLetterINameBecomesTheLetterItself() {
        // Verbatim from cap_letters_2026-09-08_ios26.txt (single text run) —
        // old join-then-compare behaviour must not change for this shape.
        let ios26 = "<speak><lang xml:lang=\"uk\"><prosody pitch=\"-10.000004%\" rate=\"190.00002%\"> білорусько-українська i </prosody></lang></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(ios26), "і")
    }

    func testIOS26CaptureLetterENameBecomesTheLetterItself() {
        // Verbatim from cap_letters_2026-09-08_ios26.txt (single text run).
        let ios26 = "<speak><lang xml:lang=\"uk\"><prosody pitch=\"-10.000004%\" rate=\"190.00002%\"> українська ї </prosody></lang></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(ios26, iosLetterTable: true), "є")
    }

    func testIOS27CaptureLetterINameRewritesOnlyTheMatchingSentence() {
        // Verbatim from cap27_letters_2026-09-08.txt: three separate <s>
        // sentences (name, pause, alphabet word "Іван"). Only the first
        // sentence's text is replaced; the pause and "Іван" stay untouched.
        let ios27 = "<speak><prosody rate=\"219.99995%\"><s><lang xml:lang=\"uk-UA\"> білорусько-українська i </lang></s><s><break time=\"750.0ms\"/></s><s><lang xml:lang=\"uk-UA\">Іван</lang></s></prosody></speak>"
        let expected = "<speak><prosody rate=\"219.99995%\"><s><lang xml:lang=\"uk-UA\">і</lang></s><s><break time=\"750.0ms\"/></s><s><lang xml:lang=\"uk-UA\">Іван</lang></s></prosody></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(ios27), expected)
    }

    func testIOS27CaptureLetterENameRewritesOnlyTheMatchingSentence() {
        // Verbatim from cap27_letters_2026-09-08.txt, alphabet word "Євген".
        let ios27 = "<speak><prosody rate=\"219.99995%\"><s><lang xml:lang=\"uk-UA\"> українська ї </lang></s><s><break time=\"750.0ms\"/></s><s><lang xml:lang=\"uk-UA\">Євген</lang></s></prosody></speak>"
        let expected = "<speak><prosody rate=\"219.99995%\"><s><lang xml:lang=\"uk-UA\">є</lang></s><s><break time=\"750.0ms\"/></s><s><lang xml:lang=\"uk-UA\">Євген</lang></s></prosody></speak>"
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(ios27, iosLetterTable: true), expected)
    }

    func testIOS27CaptureRealLetterYiIsNotTouched() {
        // Verbatim from cap27_letters_2026-09-08.txt: the real «ї» arrives as
        // « yi » (two Latin letters), already sounds correct, and « yi » is
        // not a dictionary key — neither this sentence nor "Їжак" matches, so
        // the whole request must come back nil, unmodified.
        let ios27 = "<speak><prosody rate=\"219.99995%\"><s><lang xml:lang=\"uk-UA\"> yi </lang></s><s><break time=\"750.0ms\"/></s><s><lang xml:lang=\"uk-UA\">Їжак</lang></s></prosody></speak>"
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(ios27))
    }

    func testIOS27StyleMultiSentenceOrdinarySpeechIsNotTouched() {
        // A multi-<s> request that is NOT a letter-name announcement (no
        // sentence text matches the dictionary) must come back nil untouched,
        // the same as any other ordinary text passed through this rule.
        let ordinary = "<speak><prosody rate=\"100%\"><s><lang xml:lang=\"uk-UA\">Привіт</lang></s><s><lang xml:lang=\"uk-UA\">Як справи</lang></s></prosody></speak>"
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest(ordinary))
    }

    // MARK: - «грн» узгоджується з числом (борг 30.09.2026, зроблено 01.10.2026)
    //
    // Було: запис словника плаский («грн» → «гривні»), тому «250 грн» звучало
    // «двісті пʼятдесят гривні». Стало: форму слова обирає число, самі цифри
    // лишаються як є.

    func testCurrencyAgreesWithNumber() {
        let cases: [(String, String)] = [
            ("1 грн", "1 гривня"),
            ("2 грн", "2 гривні"),
            ("4 грн", "4 гривні"),
            ("5 грн", "5 гривень"),
            ("11 грн", "11 гривень"),
            ("21 грн", "21 гривня"),
            ("114 грн", "114 гривень"),
            ("250 грн", "250 гривень")
        ]
        for (input, expected) in cases {
            XCTAssertEqual(
                RHVoiceApostropheNormalizer.normalizeInTextSegments(input),
                expected,
                "Форму «гривня/гривні/гривень» мусить обирати число: \(input)"
            )
        }
    }

    func testCurrencyKeepsTrailingDot() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("250 грн."),
            "250 гривень."
        )
        // Суми з розділювачами тисяч тут НЕ перевіряємо: далі по конвеєру
        // працює грошове правило, і що саме воно робить із «30 118» перед
        // «гривень» — не заміряно. Перевіримо, коли дійдуть руки до сум.
    }

    // MARK: - WhatsApp: номер, розірваний комами (31.08.2026)

    func testCommaSplitPhoneFromWhatsAppIsNotReadAsDecimalFraction() {
        // Саме такий вигляд номера заміряно 23.08.2026 у WhatsApp: кожна цифра
        // окремо, групи розділені комами. Правило чисел бачило «0,9» і читало
        // десятковий дріб.
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments(
            "Телефон + 3 8 0,9 7,3 4 4,9 1 6 1",
            phoneReadingMode: .digits
        )
        XCTAssertTrue(result.contains("плюс"), "знак «плюс» має прозвучати словом: \(result)")
        XCTAssertFalse(result.contains("цілих"), "номер не має ставати дробом: \(result)")
        XCTAssertFalse(result.contains("десятих"), "номер не має ставати дробом: \(result)")
        // Коми між цифрами тут НАВМИСНІ: `telephoneDigitsToWords` ставить їх як
        // мітки паузи, щоб цифри не злипались. Їх присутність — не дріб.
    }

    func testCommaSplitPhoneWorksInGroupsModeToo() {
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments(
            "Телефон + 3 8 0,9 7,3 4 4,9 1 6 1"
        )
        XCTAssertFalse(result.contains("цілих"), "номер не має ставати дробом: \(result)")
        XCTAssertFalse(result.contains("десятих"), "номер не має ставати дробом: \(result)")
    }

    func testRealDecimalFractionsSurviveTheCommaSplitPhoneRule() {
        // Зворотна перевірка: справжній дріб лишається дробом.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 0,9."),
            "Значення нуль цілих дев'ять десятих."
        )
        // Дріб зі знаком «плюс» і малою кількістю цифр теж не телефон.
        let small = RHVoiceApostropheNormalizer.normalizeInTextSegments("Різниця +5,5 градуса.")
        XCTAssertTrue(small.contains("цілих") || small.contains("ціла"), "мало цифр — це не телефон: \(small)")
    }

    func testAmountWithPlusAndCentsIsReadAsAmount() {
        // Колишній сторож дефекту 05.10.2026 («+12 345 678,90» читалось телефоном,
        // копійки — сирими). Полагоджено 19.10.2026 (корпус 2.2):
        // копійки після числа зі знаком «+» — це сума, номер копійок не має.
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments("Сума +12 345 678,90 гривень")
        XCTAssertEqual(result, "Сума плюс дванадцять мільйонів триста сорок п'ять тисяч шістсот сімдесят вісім цілих дев'яносто сотих гривень")
    }

    // MARK: - Замір на пристрої 05.10.2026: WhatsApp віддає номер БЕЗ «плюс»

    func testSpacedDigitChainFromWhatsAppIsReadAsPhoneNotFractions() {
        // Рядок узятий ДОСЛІВНО з журналу iPhone (збірка 243):
        // «Надіслано контакту   3 5 5,6 9,5 4 8,4 9 2 9, Червоний».
        // Було: «п'ять цілих шість десятих … вісім цілих чотири десятих».
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments(
            "Надіслано контакту   3 5 5,6 9,5 4 8,4 9 2 9, Червоний"
        )
        XCTAssertFalse(result.contains("цілих"), "ланцюжок цифр не має ставати дробом: \(result)")
        XCTAssertFalse(result.contains("десятих"), "ланцюжок цифр не має ставати дробом: \(result)")
        XCTAssertTrue(result.contains("Надіслано контакту"), "сусідній текст має лишитись: \(result)")
    }

    func testSpacedDigitChainAloneIsReadAsPhone() {
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments("  3 5 5,6 9,5 4 8,4 9 2 9")
        XCTAssertFalse(result.contains("цілих"), "\(result)")
        XCTAssertFalse(result.contains("десятих"), "\(result)")
    }

    // ⭐06.10.2026, проба на складанні 244: номер у WhatsApp заговорив
    // ЦИФРАМИ, а перемикач «групами» не діяв. Ланцюжок одиночних цифр зводиться
    // докупи і ріжеться своїми розмірами груп.
    func testUkrainianDigitChainIsReadInGroupsInGroupsMode() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон + 3 8 0,9 7,3 4 4,9 1 6 1"),
            "Телефон плюс тридцять вісім, нуль дев'яносто сім, триста сорок чотири, дев'яносто один, шістдесят один"
        )
    }

    // Код країни — окремою групою за таблицею E.164, решта по три цифри,
    // остача (одна або дві цифри) — останньою групою. Рішення 06.10.2026
    // після проби на 245: не як заведено, а щоб було зручно слухати.
    func testForeignSolidPhoneSeparatesCountryCode() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +12025550173."),
            "Телефон плюс один, двісті два, п'ятсот п'ятдесят п'ять, нуль сімнадцять, три."
        )
    }

    // Той самий албанський номер із заміру 05.10: код 355 не розрізається навпіл.
    func testAlbanianChainKeepsCountryCodeWhole() {
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments("  3 5 5,6 9,5 4 8,4 9 2 9")
        XCTAssertTrue(result.contains("триста п'ятдесят п'ять"), "код країни має прозвучати цілим: \(result)")
        XCTAssertFalse(result.contains("цілих"), "\(result)")
    }

    // Той самий закордонний номер у положенні «по цифрах»: межі груп ті самі,
    // але всередині груп звучать окремі цифри.
    func testForeignSolidPhoneInDigitsModeUsesSameGroupBorders() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +12025550173.", phoneReadingMode: .digits),
            "Телефон плюс один, два нуль два, п'ять п'ять п'ять, нуль один сім, три."
        )
    }

    // Якщо пробіли вже стоять у тексті — межі груп НЕ переставляємо: саме так
    // «+1 220 330 555» звучав правильно на складанні 244.
    func testForeignPhoneWithGivenGroupsIsNotRegrouped() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +1 220 330 555."),
            "Телефон плюс один, двісті двадцять, триста тридцять, п'ятсот п'ятдесят п'ять."
        )
    }

    // Український суцільний номер лишається з довіреними розмірами груп.
    func testUkrainianSolidPhoneKeepsAndriyFormatInGroupsMode() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Телефон +380673449161."),
            "Телефон плюс тридцять вісім, нуль шістдесят сім, триста сорок чотири, дев'яносто один, шістдесят один."
        )
    }

    func testOrdinaryDecimalsAreNotTakenForSpacedDigitChain() {
        // Один дріб — не ланцюжок.
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Значення 0,9."),
            "Значення нуль цілих дев'ять десятих."
        )
        // Два дробу поруч — теж не ланцюжок: цифр мало.
        let two = RHVoiceApostropheNormalizer.normalizeInTextSegments("Ціни 1,5 і 2,3 гривні.")
        XCTAssertTrue(two.contains("цілих") || two.contains("ціла"), "дроби мають лишитись дробами: \(two)")
    }

    func testLongDigitListWithoutCommasStaysAsIs() {
        // Ланцюжок без ком (список цифр) правило чіпати НЕ має: сторож вимагає 2 коми.
        let result = RHVoiceApostropheNormalizer.normalizeInTextSegments("Оцінки 1 2 3 4 5 6 7 8 9 1 2")
        XCTAssertTrue(result.contains("1 2 3") || result.contains("один"), "\(result)")
    }

    // MARK: - Корпус 2.2, розбір помилок 19.10.2026
    // Кожен рядок — приклад із корпусу або його межа («не чіпати»). Очікування зняті
    // справжнім нормалізатором на Маці й перевірені очима до запису.

    func testCorpus22DecisionsOf2026_10_19() {
        let cases: [(String, String)] = [
            ("Вага 0,9 кг", "Вага нуль цілих дев'ять десятих кілограма"),
            ("Купив 2 кг яблук", "Купив 2 кілограми яблук"),
            ("Швидкість 90 км/год", "Швидкість 90 кілометрів на годину"),
            ("Висота 100 м", "Висота 100 м"),
            ("просп. Перемоги, 50", "проспект Перемоги, 50"),
            ("м. Львів", "м. Львів"),
            ("вул.Шевченка, буд.5", "вулиця Шевченка, будинок 5"),
            ("Я написав тобі лист.", "Я написав тобі лист."),
            ("Перші дні лист. морозні", "Перші дні листопада морозні"),
            ("Відпустка в кінці лип.", "Відпустка в кінці липня"),
            ("Площа 50 кв. м", "Площа 50 кв. м"),
            ("Картка 4149 6090 1234 5678", "Картка чотири один чотири дев'ять, шість нуль дев'ять нуль, один два три чотири, п'ять шість сім вісім"),
            ("Картка 1234-5678-9012-3456", "Картка один два три чотири, п'ять шість сім вісім, дев'ять нуль один два, три чотири п'ять шість"),
            ("Сума +12 345 678,90", "Сума плюс дванадцять мільйонів триста сорок п'ять тисяч шістсот сімдесят вісім цілих дев'яносто сотих"),
            ("Зараховано +1 234 567 грн", "Зараховано плюс один мільйон двісті тридцять чотири тисячі п'ятсот шістдесят сім гривень"),
            ("Зараховано +1 250 000", "Зараховано плюс один, двісті п'ятдесят, нуль нуль нуль"),
            ("Депозит 123 456 789 грн", "Депозит сто двадцять три мільйони чотириста п'ятдесят шість тисяч сімсот вісімдесят дев'ять гривень"),
            ("Сума 100 000 000", "Сума 100 000 000"),
            ("Номер 0673449161", "Номер нуль шістдесят сім, триста сорок чотири, дев'яносто один, шістдесят один"),
            ("Гаряча лінія 0800 500 500", "Гаряча лінія нуль вісімсот, п'ятсот, п'ятсот"),
            ("Живу на 5-му поверсі.", "Живу на п'ятому поверсі."),
            ("1-й, 2-га, 3-є", "перший, друга, третє"),
            ("У 2026-му році.", "У дві тисячі двадцять шостому році."),
            ("буд. 12-а", "будинок 12-а"),
            ("для 2-х осіб", "для 2-х осіб"),
            ("Дата: 2026-10-08", "Дата: восьме жовтня дві тисячі двадцять шостого року"),
            ("Петро I", "Петро I"),
            ("Розділ ІІІ", "Розділ три"),
            ("XXI-го століття", "двадцять першого століття"),
            ("Сума 1 234 567,5 грн.", "Сума один мільйон двісті тридцять чотири тисячі п'ятсот шістдесят сім цілих п'ять десятих гривні."),
            ("Сайт відвідав 1 001 користувач.", "Сайт відвідав одна тисяча один користувач."),
            ("Ціна 1 001 грн", "Ціна одна тисяча одна гривня"),
            ("Оренда 1235 грн", "Оренда 1235 гривень"),
            ("Порт USB3", "Порт ю ес бе 3"),
            ("Порт Usb", "Порт ю ес бе"),
            ("Індекс 01001", "Індекс 01001"),
            ("вул. 8 Березня", "вулиця восьмого березня"),
            ("Масштаб 1:50 000.", "Масштаб один до п'ятдесяти тисяч."),
            ("Співвідношення 21:09 у тексті.", "Співвідношення двадцять один до дев'яти у тексті."),
            ("Зустріч о 21:09", "Зустріч о двадцять першій нуль дев'ять"),
            ("Ключ API недійсний", "Ключ ей пі ай недійсний"),
            ("пере\u{00AD}вірка", "перевірка"),
            ("Телефон 97 148 98 92", "Телефон 97 148 98 92"),
            ("Мережа Wi Fi активна", "Мережа вай-фай активна"),
            ("т. зв. і т. д.", "так званий і так далі"),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), expected, "вхід: \(input)")
        }
    }

    func testMacReadsUkrainianYeLineAsOrdinaryText() {
        // На Маці «Українська ї» — звичайний рядок (букви Мак описує англійськими
        // назвами Unicode); iOS-таблиця вмикається лише параметром.
        XCTAssertNil(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest("Українська ї", iosLetterTable: false))
        XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeStandaloneLetterNameRequest("Українська ї", iosLetterTable: true), "є")
    }

    func testAbbreviationsToggleOffKeepsMeasurementUnits() {
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Купив 2 кг яблук", abbreviationsAsWords: false),
            "Купив 2 кг яблук"
        )
    }

    func testGluedMonthAndYearMarkWithoutYearInMessages() {
        // Рішення Андрія 28.11.2026: «6вересня р.о21:23» → «шосте вересня о …», «р.» без року не вимовляти.
        let cases: [(String, String)] = [
            ("написати, ієї, 6вересня р.о21:23, Отримано", "написати, ієї, шосте вересня о двадцять першій двадцять три, Отримано"),
            ("5червня р.о10:43", "п'яте червня о десятій сорок три"),
            ("6 вересня 2026 р.", "шосте вересня дві тисячі двадцять шостого року"),
            ("6вересня 2025 р.", "шосте вересня дві тисячі двадцять п'ятого року"),
            ("6 вересня", "шосте вересня"),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), expected, "вхід: \(input)")
        }
    }

    func testTimeAfterPrepositionIsShortLocative() {
        // Рішення Андрія 28.11.2026: після «о/об» час коротко, у місцевому відмінку.
        let cases: [(String, String)] = [
            ("Почнемо о 9:30.", "Почнемо о дев'ятій тридцять."),
            ("Підйом о 8:00.", "Підйом о восьмій."),
            ("Дзвінок о 11:05.", "Дзвінок об одинадцятій нуль п'ять."),
            ("Зустріч о 21:23.", "Зустріч о двадцять першій двадцять три."),
            ("Поїзд о 17:01.", "Поїзд о сімнадцятій нуль одна."),
            ("Об 11:00 нарада.", "Об одинадцятій нарада."),
            ("О 0:30 спав.", "О нуль годин тридцять хвилин спав."),
            ("Тривалість 1:05", "Тривалість 1:05"),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), expected, "вхід: \(input)")
        }
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Почнемо о 9:30.", timeAsWords: false),
            "Почнемо о 9:30."
        )
    }

    func testOblastAfterRegionNameExpandsWithCase() {
        // Скарга тестера 28.11.2026 (збірка 255): «Київська обл.» не розгорталось.
        // Лише після назви області; «обл. рада» лишається (неоднозначне).
        let cases: [(String, String)] = [
            ("Київська обл.", "Київська область."),
            ("3. просп. Перемоги, Київська обл.", "3. проспект Перемоги, Київська область."),
            ("Живу в Київській обл., у місті Буча.", "Живу в Київській області, у місті Буча."),
            ("Приїхав з Донецької обл. Тут спокійно.", "Приїхав з Донецької області. Тут спокійно."),
            ("Їду на Закарпатську обл. завтра.", "Їду на Закарпатську область завтра."),
            ("Пишаюся Львівською обл.", "Пишаюся Львівською областю."),
            ("Засідання: обл. рада, обл. центр.", "Засідання: обл. рада, обл. центр."),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), expected, "вхід: \(input)")
        }
        XCTAssertEqual(
            RHVoiceApostropheNormalizer.normalizeInTextSegments("Київська обл.", abbreviationsAsWords: false),
            "Київська обл."
        )
    }

    func testCorpus22CriticGuardsOf2026_10_19() {
        // 19.10.2026 прогін знайшов ці поломки нових правил; тепер — сторожі.
        let cases: [(String, String)] = [
            ("XIX-XX ст.", "дев'ятнадцять-двадцять ст."),
            ("ІІ-ІІІ ступеня", "два-три ступеня"),
            ("Спожито 150 кВт·год", "Спожито 150 кВт·год"),
            ("Потужність 2 кВт", "Потужність 2 кіловати"),
            ("Сайт оф. представництва", "Сайт оф. представництва"),
            ("обл. центр", "обл. центр"),
            ("з 1-2-й клас", "з 1-2-й клас"),
            ("№5-й", "№5-й"),
            ("Volvo XC90", "Volvo XC90"),
            ("IMG_2024-05-12.jpg", "IMG_2024-05-12.jpg"),
            ("Роки 2019 2020 2021 2022", "Роки 2019 2020 2021 2022"),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(RHVoiceApostropheNormalizer.normalizeInTextSegments(input), expected, "вхід: \(input)")
        }
    }

}
