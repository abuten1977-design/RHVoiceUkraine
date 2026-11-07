# RHVoice Ukraine — Стан проєкту (2026-05-09)

## Що це

Український синтезатор мовлення для VoiceOver на macOS та iOS. Використовує рушій RHVoice (C++).

## Як влаштовано

Застосунок (app) — екран налаштувань, вибір голосів, повзунки швидкості/тону.
Extension (плагін) — невидима частина, iOS/macOS викликає її, коли VoiceOver хоче говорити.
Рушій (RHVoice C++) — перетворює текст на звук.

Зв'язок: VoiceOver просить extension озвучити текст, extension викликає рушій, отримує звук, віддає VoiceOver.

## Поточний стан

macOS: ПРАЦЮЄ. Синхронний синтез, швидкість/тон/гучність застосовуються, усі голоси доступні.

iOS: НЕ ПРАЦЮЄ повністю. Голоси з'являються у VoiceOver (після перезавантаження iPhone), але МОВЧАТЬ під час навігації. У попередньому прослуховуванні всередині застосунку — говорять.

## Що зроблено (хронологія)

1. Синхронний синтез (macOS) — прибрали ring buffer, зробили як у eSpeak
2. Швидкість — логарифмічна крива, dont_clip_rate завжди
3. Параметри — pitch/volume/rate з налаштувань передаються в рушій
4. Тег iOS — виправлено на "Speech Synthesizer" (як у eSpeak/Piper)
5. SPM-рефакторинг — C++ компілюється з вихідних кодів (не .a файли)
6. iOS синхронний синтез — прибрали стрімінг, зробили як на macOS
7. Усі 4 голоси завжди видно (без фільтрації)
8. Завантажено багато TestFlight-білдів

## Головна нерозв'язана проблема

На iPhone голоси МОВЧАТЬ під час навігації VoiceOver. З'являються у списку, але не говорять. У попередньому прослуховуванні всередині застосунку — працюють.

Можливі причини (не перевірено):
- Extension падає під час виклику від VoiceOver
- Синтез надто повільний, і VoiceOver не дочікується
- App Group не працює, і extension не може ініціалізувати рушій
- Якась різниця між тим, як VoiceOver викликає extension, і тим, як app викликає preview

## Документи з дослідженнями

docs/analysis-espeak-ios.md — повний аналіз eSpeak iOS (як працює, реєстрація, аудіо)
docs/analysis-piper-ios.md — повний аналіз Piper iOS
docs/analysis-rhvoice-ios.md — аналіз нашого iOS extension
docs/espeak-vs-rhvoice-changes.md — порівняння eSpeak і нашого коду, список відмінностей
docs/code-structure-map.md — карта всіх файлів проєкту і зв'язків
docs/ios-audit-roadmap.md — дорожня карта iOS-виправлень
docs/macos-audit-results.md — аудит macOS-версії
docs/spm-refactoring-plan.md — план переходу на SPM
docs/streaming-implementation-plan.md — план стрімінгу (скасовано, повернулися до синхронного)

## Ключові файли

UkrainianVoicesApp/Extension/Provider/UkrainianSpeechSynthesizer.swift — головний файл extension
UkrainianVoicesApp/Extension/Info-iOS.plist — реєстрація extension в iOS
UkrainianVoicesApp/Shared/RHVoiceSharedSettings.swift — налаштування
UkrainianVoicesApp/project.yml — конфігурація проєкту (XcodeGen)
RHVoiceCore/Package.swift — SPM-пакет із C++ рушієм

## Збірка

macOS: bash ~/Desktop/rebuild.sh
iOS: git push + GitHub Actions workflow "iOS Unsigned Manual Build" + завантажити + xcodebuild -exportArchive з upload у TestFlight

## Репозиторій

git@github.com:abuten1977-design/RHVoiceUkraine.git
Гілка: ci/macos-gates-2026-04-26
