# macOS VoiceOver build: підпис через GitHub Actions (що потрібно)

Ця інструкція стосується workflow:
- `.github/workflows/build-mac-signed.yml`

## Навіщо це потрібно

Для поточної macOS-лінії ми більше **не використовуємо** entitlement
`com.apple.developer.speech-synthesis-provider`.

Робоча гіпотеза після перевірки Apple docs і логів: цей entitlement був зайвим і сам перетворював extension на restricted-код.

Тому зараз мета простіша:
- звичайний підпис app/appex
- sandbox + app group
- без додаткового provisioning profile заради speech provider

## Що треба підготувати (один раз)

### 1) Certificate (.p12)

Експортуй із Keychain Access сертифікат, яким підписуватимеш (зазвичай `Apple Development`), у `.p12` + пароль.

Секрети GitHub:
- `MACOS_CODESIGN_P12_BASE64` — base64 від файлу `.p12`
- `MACOS_CODESIGN_P12_PASSWORD` — пароль від `.p12`

### 2) Signing identity

Потрібні лише:
- `MACOS_TEAM_ID` — Team ID
- `MACOS_CODE_SIGN_IDENTITY` — рядок identity, наприклад `Apple Development: Andriy Butenko (ABCDE12345)`

## Як запустити

1) Завантаж секрети в репозиторій GitHub (Settings → Secrets and variables → Actions).
2) Запусти workflow `Build RHVoice Mac (Signed)` вручну.
3) Завантаж artifact `macos-signed-build` і встанови на Mac.

## Що перевірити на Mac після встановлення

1) Логи більше не повинні містити:
- `Disallowing … no eligible provisioning profiles found`
- `Restricted entitlements not validated`

2) Після натискання “Apply enabled voices to system” у VoiceOver мають з'явитися голоси.
