# RHVoiceKit.xcframework (iOS device + macOS) — навіщо і як використовувати

## Навіщо

Ми хочемо, щоб **той самий рушій** (Objective‑C++ bridge + буферизація + cancel‑логіка) використовувався:
- в iOS app
- в iOS VoiceOver extension
- в macOS app
- в macOS VoiceOver extension

Для цього зручно збирати `RHVoiceKit` як `XCFramework`, щоб не розмножувати різні копії `RHVoiceEngine` по проєкту.

Важливо: це не замінює збірку/підпис готового застосунку. `XCFramework` розв'язує лише питання спільної кодової бази рушія.

## Що всередині

Артефакт `RHVoiceKit.xcframework.zip` містить збірки:
- iOS **device** (iphoneos)
- macOS (x86_64)

Симулятор не включено навмисно (за поточним запитом).

## Де збирається

GitHub Actions workflow:
- `.github/workflows/build-rhvoicekit-xcframework.yml`

Artifact name:
- `rhvoicekit-xcframework`
