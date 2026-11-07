import XCTest

/// Сторож дефекту, знайденого 14.09.2026
/// (iPhone 12 mini, iOS 26.6.2, збірка 231): після оновлення словники
/// замін переставали діяти й оживали лише після того, як користувач видаляв
/// записи і створював такі самі заново.
///
/// Причина: одна невдала спроба читання файлу перетворювалася на ПОРОЖНІЙ словник,
/// і при цьому підпис файлу запам'ятовувався як оброблений. Далі кеш вважав,
/// що цей файл він уже прочитав, і до нього не повертався — користувацькі
/// заміни зникали доти, доки файл не перезапишуть вручну.
final class AbbreviationDictionaryCacheTests: XCTestCase {

    private let signatureA = AbbreviationDictionaryFileSignature(
        exists: true, modificationDate: Date(timeIntervalSince1970: 1_000), size: 42)
    private let signatureB = AbbreviationDictionaryFileSignature(
        exists: true, modificationDate: Date(timeIntervalSince1970: 2_000), size: 77)

    private let userEntry = AbbreviationDictionaryEntry(
        abbreviation: "смт", replacement: "селище міського типу")

    func testSuccessfulReadIsAppliedAndSignatureRemembered() {
        let cache = AbbreviationDictionaryCache()
        let decision = cache.apply(loadResult: .success([userEntry]), signature: signatureA, source: "test")

        guard case .applied = decision else {
            return XCTFail("успішне читання має застосовуватися, отримано: \(decision)")
        }
        XCTAssertTrue(cache.cachedEntriesForTesting.contains(userEntry))
        XCTAssertEqual(cache.cachedSignatureForTesting, signatureA)
    }

    func testReadFailureKeepsPreviousEntries() {
        let cache = AbbreviationDictionaryCache()
        cache.apply(loadResult: .success([userEntry]), signature: signatureA, source: "test")

        let decision = cache.apply(loadResult: .failure(.unreadableFile), signature: signatureB, source: "test")

        XCTAssertEqual(decision, .keptPreviousAfterReadFailure)
        XCTAssertTrue(
            cache.cachedEntriesForTesting.contains(userEntry),
            "помилка читання не повинна стирати вже відомі користувацькі заміни"
        )
    }

    func testReadFailureDoesNotRememberSignature() {
        // Найголовніше: якщо запам'ятати підпис після невдачі, кеш вирішить, що
        // файл уже прочитано, і користувацькі заміни не повернуться НІКОЛИ.
        let cache = AbbreviationDictionaryCache()
        cache.apply(loadResult: .success([userEntry]), signature: signatureA, source: "test")

        cache.apply(loadResult: .failure(.unreadableFile), signature: signatureB, source: "test")

        XCTAssertEqual(
            cache.cachedSignatureForTesting, signatureA,
            "після помилки читання підпис мусить лишитися попереднім, інакше повторної спроби не буде"
        )
    }

    func testMissingFileIsNotTreatedAsReadFailure() {
        // «Файлу немає» — законний випадок: користувацьких замін просто немає.
        // Він має застосовуватися як успіх, залишаючи вбудовані заміни.
        let cache = AbbreviationDictionaryCache()
        let empty = AbbreviationDictionaryFileSignature(exists: false, modificationDate: nil, size: 0)

        let decision = cache.apply(loadResult: .success([]), signature: empty, source: "test")

        guard case .applied = decision else {
            return XCTFail("відсутність файлу — не помилка читання, отримано: \(decision)")
        }
        XCTAssertEqual(cache.cachedSignatureForTesting, empty)
        XCTAssertFalse(cache.cachedEntriesForTesting.isEmpty, "вбудовані заміни мають лишитися")
    }

    func testRecoveryAfterFailureWhenFileBecomesReadableAgain() {
        let cache = AbbreviationDictionaryCache()
        cache.apply(loadResult: .success([userEntry]), signature: signatureA, source: "test")
        cache.apply(loadResult: .failure(.unreadableFile), signature: signatureB, source: "test")

        let recovered = AbbreviationDictionaryEntry(abbreviation: "обл.", replacement: "область")
        let decision = cache.apply(loadResult: .success([recovered]), signature: signatureB, source: "test")

        guard case .applied = decision else {
            return XCTFail("після відновлення читання записи мають застосуватися")
        }
        XCTAssertTrue(cache.cachedEntriesForTesting.contains(recovered))
        XCTAssertEqual(cache.cachedSignatureForTesting, signatureB)
    }

    // MARK: - Повторна спроба після збою

    /// Чекає, поки кеш зробить очікувану кількість походів по файл.
    private func waitForReads(_ cache: AbbreviationDictionaryCache, expected: Int, timeout: TimeInterval = 2) {
        let deadline = Date().addingTimeInterval(timeout)
        while cache.readAttemptCount < expected && Date() < deadline {
            usleep(10_000)
        }
    }

    func testNoFileReadsWhenNothingChangedAndNoFailure() {
        // Шлях мовлення: підпис той самий, збоїв не було — файл читати НЕ МОЖНА.
        // Зайве введення-виведення тут уже підвішувало голос.
        let signature = signatureA
        let cache = AbbreviationDictionaryCache(
            loadEntries: { .success([self.userEntry]) },
            readSignature: { signature },
            now: { Date() }
        )
        cache.apply(loadResult: .success([userEntry]), signature: signature, source: "seed")
        let readsAfterSeed = cache.readAttemptCount

        for _ in 0..<50 { cache.reloadIfFileChanged() }

        XCTAssertEqual(cache.readAttemptCount, readsAfterSeed, "при незмінному підписі кеш не повинен ходити по файл")
    }

    func testFailureDoesNotCauseReadOnEverySegment() {
        // Блокер: після збою підпис навмисно не
        // запам'ятовується, тому «змінився» істинне завжди — без кулдауну
        // читання траплялося б на кожен шматок фрази.
        var clock = Date(timeIntervalSince1970: 10_000)
        let cache = AbbreviationDictionaryCache(
            loadEntries: { .failure(.unreadableFile) },
            readSignature: { self.signatureA },
            now: { clock }
        )
        cache.apply(loadResult: .failure(.unreadableFile), signature: signatureA, source: "seed")
        let readsAfterSeed = cache.readAttemptCount

        // 120 шматків мовлення за ті самі пів секунди за годинником
        for _ in 0..<120 { cache.reloadIfFileChanged() }
        clock = clock.addingTimeInterval(0.5)
        for _ in 0..<120 { cache.reloadIfFileChanged() }

        XCTAssertEqual(cache.readAttemptCount, readsAfterSeed, "усередині кулдауну повторних читань бути не повинно")
    }

    func testFailureIsRetriedAfterCooldown() {
        var clock = Date(timeIntervalSince1970: 10_000)
        var result: Result<[AbbreviationDictionaryEntry], AbbreviationDictionaryError> = .failure(.unreadableFile)
        let cache = AbbreviationDictionaryCache(
            loadEntries: { result },
            readSignature: { self.signatureA },
            now: { clock }
        )
        cache.apply(loadResult: .failure(.unreadableFile), signature: signatureA, source: "seed")
        let readsAfterSeed = cache.readAttemptCount

        clock = clock.addingTimeInterval(3)      // кулдаун минув
        result = .success([userEntry])           // файл знову читається
        cache.reloadIfFileChanged()
        waitForReads(cache, expected: readsAfterSeed + 1)

        XCTAssertEqual(cache.readAttemptCount, readsAfterSeed + 1, "після кулдауну має бути рівно одна нова спроба")
        XCTAssertTrue(cache.cachedEntriesForTesting.contains(userEntry), "відновлений словник має застосуватися")
        XCTAssertEqual(cache.cachedSignatureForTesting, signatureA)
    }
}
