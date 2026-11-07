# Чек-лист перед компіляцією (PRE-BUILD CHECKLIST)

Перед кожним запуском збірки (Build) я, ШІ-кодер (Kiro), зобов'язаний перевірити:
- [ ] **Синтаксис:** Чи немає пропущених дужок, одруківок або нерозв'язаних конфліктів злиття (merge conflicts)?
- [ ] **Правила ARC:** Чи всюди коректно використовуються `__bridge_retained` (під час передавання NSData в C++) і `__bridge_transfer` (під час повернення з C++)? Чи немає ризику витоків пам'яті?
- [ ] **Потокобезпечність:** Чи немає синхронних блокувань (locks/mutex) усередині `internalRenderBlock`? Чи виключено функції `usleep` в аудіопотоці?
- [ ] **VoiceOver UI:** Чи застосовано трейти `.adjustable` до всіх повзунків?

**Лише після того, як усі 4 пункти підтверджено за кодом, дозволяється запускати збірку.**

---

## Конкретні файли для перевірки:

### 1. RHVoiceEngine.mm
- `play_speech_callback`: використовує `__bridge_retained` для передавання NSData в C++ буфер
- `synthesizeStreaming:`: використовує `__bridge_transfer` для повернення NSData з C++ буфера
- `ThreadSafeRingBuffer<void*, 1024>`: немає блокувань у push/pop

### 2. UkrainianSpeechSynthesizer.swift
- `internalRenderBlock`: НЕМАЄ `usleep`, НЕМАЄ циклів очікування
- Повертає тишу, якщо даних немає
- `outputDataQueue.sync`: лише для читання даних, не для очікування

### 3. ContentView.swift і SettingsView.swift
- Усі `Slider` мають `.accessibilityAddTraits(.isAdjustable)`
- Усі `Slider` мають `.accessibilityLabel`, `.accessibilityValue`, `.accessibilityHint`

### 4. Package.swift
- Додано залежність `sentry-cocoa`
- Sentry ініціалізовано в `UkrainianVoicesApp.swift`

---

## Якщо знайдено помилку:
1. **НЕ КОМПІЛЮВАТИ**
2. Виправити помилку
3. Повернутися до чек-листа
4. Перевірити всі пункти знову
5. Лише потім компілювати
