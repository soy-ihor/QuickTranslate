# QuickTranslate

[English](README.md) · **Українська**

<img src="docs/icon.png" width="96" align="right" alt="Іконка QuickTranslate">

Маленький перекладач для верхнього меню macOS. Натискаєш хоткей, пишеш текст, і переклад з'являється одразу під час набору. Програма використовує вбудований перекладач Apple із завантаженими мовами, тож текст не залишає твій Mac.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/panel-dark.png">
    <img src="docs/panel.png" width="440" alt="Панель QuickTranslate">
  </picture>
</p>
<p align="center">
  <img src="docs/menu.png" width="300" alt="Меню QuickTranslate">
</p>

- **Один хоткей** відкриває невелику панель у стилі Liquid Glass під іконкою в меню. За замовчуванням це ⌃⌥T, його можна змінити на будь-яку зручну комбінацію.
- **Переклад під час набору** робить вбудований перекладач Apple (Translation framework).
- **Тільки на пристрої.** У списку лише мови, завантажені в системних налаштуваннях, і переклад працює з ними без інтернету.
- **Detect Language** сам визначає мову тексту, або мову можна вибрати вручну. ⇄ міняє мови місцями.
- **↩ копіює переклад** і закриває панель, тож його можна одразу вставити. Закриття після копіювання можна вимкнути.
- **✕ стирає текст**, ⌘Z повертає його.
- **Панель росте разом із текстом**, а спочатку займає лише один рядок.
- **Легка.** Нативний Swift, без бібліотек, близько 13 МБ пам'яті й 0% процесора у спокої. Не потребує дозволів Accessibility чи Input Monitoring.

Потрібна macOS 26.4 або новіша на Apple Silicon.

## Встановлення

Завантаж `QuickTranslate.zip` зі сторінки [Releases](../../releases), розпакуй і перенеси `QuickTranslate.app` у папку Applications.

Програма не проходила перевірку Apple (notarization), тому при першому запуску macOS її заблокує. Відкрий **System Settings → Privacy & Security** і натисни **Open Anyway**, або виконай:

```bash
xattr -dr com.apple.quarantine /Applications/QuickTranslate.app
```

## Як додати мови

QuickTranslate показує лише мови, завантажені для перекладу на пристрої. Щоб додати мову, відкрий **System Settings → General → Language & Region**, натисни внизу **Translation Languages…** і завантаж потрібну мову. Пункт **Download More Languages…** у кінці списків мов на панелі відкриває ці ж налаштування.

## Користування

QuickTranslate живе у верхньому меню як іконка перекладу <img src="docs/menubar-icon.png" height="22" alt="іконка в меню" align="absmiddle">.

| Дія | Результат |
|---|---|
| Хоткей (за замовчуванням ⌃⌥T) або клік по іконці | Відкрити / закрити панель |
| Набір тексту | Переклад з'являється нижче |
| ↩ | Скопіювати переклад (і закрити панель, якщо увімкнено **Close After Copying**) |
| ⇧↩ | Новий рядок |
| ✕ / ⌘Z | Стерти текст / повернути його |
| Esc або клік поза панеллю | Закрити панель |
| Правий клік по іконці | Меню: змінити хоткей, закриття після копіювання, завантажити мови, запуск при вході |

**Як змінити хоткей:** правий клік по іконці → **Change Shortcut…** і натисни нову комбінацію. Потрібна клавіша разом із ⌃, ⌥ або ⌘, або F-клавіша окремо.

## Збірка з коду

Потрібні Xcode Command Line Tools (`xcode-select --install`).

```bash
bash build.sh            # build/QuickTranslate.app
bash build.sh install    # зібрати, скопіювати в /Applications і запустити
bash build.sh dist       # build/QuickTranslate.zip, щоб поділитися
```

## Як це працює

QuickTranslate викликає Translation framework від Apple через `TranslationSession(installedSource:target:preferredStrategy:)` зі стратегією `lowLatency`. Ця стратегія працює лише з моделями на пристрої, завантаженими в **Translation Languages**. `LanguageAvailability` з тією ж стратегією показує, які мови завантажені. Мову набраного тексту визначає `NLLanguageRecognizer`.

Панель — це `NSPanel`, що не активує програму, з `NSGlassEffectView`. Тому вона отримує введення з клавіатури, але не забирає фокус у програми, в якій ти працював. Сесія перекладу створюється, коли панель відкривається, і звільняється, коли закривається. Глобальний хоткей працює через Carbon `RegisterEventHotKey`, якому не потрібні спеціальні дозволи.

Іконку програми малює `Tools/make-icon.swift` під час збірки.

## Чому без notarization?

Для notarization потрібен платний акаунт Apple Developer ($99 на рік), а QuickTranslate — безкоштовний хобі-проєкт, тому реліз підписаний лише ad-hoc. Через це macOS просить підтвердити перший запуск.

Якщо не хочеш довіряти завантаженому файлу, уся програма — це близько 1000 рядків Swift без бібліотек. Прочитай код і збери сам командою `bash build.sh install`: програма, зібрана на твоєму Mac, відкривається без жодних попереджень. SHA-256 zip-архіву релізу вказано в описі релізу.

## Ліцензія

[MIT](LICENSE)
