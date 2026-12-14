# Monix: що зроблено для правильної роботи YouTube та інших сайтів

Записано, щоб не забути. Перед змінами в `Monix/Browser/` і `Monix/Resources/adblock-*` прочитати цей файл.
Усі коміти Monix: `[skip ci]`. Збірка лише після слова автора «Збирай» (`build.yml` запускається і від кожного пушу без `[skip ci]`).

## 1. Браузер і екран
- WKWebView з підміною під Safari для комп'ютера (`WebScript.macSpoof`), розмір екрана за зовнішнім монітором (1920×1080 за замовчуванням).
- Користувацькі скрипти ставляться в `BrowserTab.install(on:screen:)` у порядку: screenSetup, source, macSpoof, `AdBlock.scriptlets`, `AdBlock.youtube`, fullscreen.
- Віддалений/хмарний браузер автор відкинув. Лишаємось на WebKit.

## 2. Повний екран (`WebScript.fullscreen`)
Рідний повний екран WKWebView на iPhone ненадійний (`isElementFullscreenEnabled` лише для відео). Тому свій поліфіл:
- Елемент розтягується через атрибути `data-mxfs`, `-a`, `-p`, `html[data-mxfs-h]` і змінні `--mx-l/t/w/h` з visualViewport.
- `document.fullscreenElement` повертає запитаний елемент (`reqEl`), інакше YouTube вважає, що повного екрана немає.
- Запит на `HTML` перенаправляється на `.html5-video-player`.
- YouTube для виходу знову викликає `requestFullscreen`. Евристика: повторний запит того ж елемента пізніше ніж за 500 мс = вихід (`unwind(true)`).
- Після виходу відновлюються inline-стилі відео та батька (знімок `snap`, `back()` на 0/150 мс і resize на 600 мс): інакше зникала картинка в малому плеєрі (на пристрої не перевірено).
- Стандартний повний екран відео: перехоплені `webkitEnterFullscreen`, `webkitSetPresentationMode('fullscreen')`, `webkitpresentationmodechanged`; викликаються події `webkitbeginfullscreen/webkitendfullscreen`; `video[data-mxfs]{object-fit:contain}`.
- Діагностика: Налаштування → «Діагностика повного екрана».
- Як це працює в YouTube (з base.js): стан «повний екран» лише коли `document.fullscreenElement` == корінь плеєра або `<video>`.

## 3. Кнопка «Пропустити рекламу»
- YouTube перевіряє `event.isTrusted`: штучний клік реклами не пропускає (`onAbnormalityDetected`).
- Справжній дотик через приватний UIKit (`TrustedTap.swift`) не спрацював (потрапляв у звичайний UIView) і був видалений. Не повертати.
- Рішення: обгортка `EventTarget.prototype.addEventListener` для `click` на елементах із класом /skip/i. Наш клік із прапорцем `__mxTrust` передається слухачу як Proxy з `isTrusted === true`. `M.click` шле такий клік на `SKIP_SEL`.
- `adblock-youtube.js` додатково сам тисне «Пропустити» кожні 500 мс при `.html5-video-player.ad-showing`.
- Перемотування реклами автор відкинув («неможливо»).

## 4. Блокування реклами
Скрипти написано з нуля за описами фільтрів uBlock Origin (uAssets, GPLv3); самі списки завантажуються під час роботи й у репозиторій не кладуться.
- **YouTube** (`Monix/Resources/adblock-youtube.js`): чистка відповідей `adPlacements`, `adSlots`, `playerAds` (також `playerResponse.*`, Shorts `entries[].command.reelWatchEndpoint.adClientParams.isAd`) через `ytInitialPlayerResponse`, `JSON.parse`, `fetch`, `XMLHttpRequest`; прискорення `setTimeout` 17000; косметичне приховування.
- **Списки** (`AdBlock.swift`, не частіше ніж раз на 6 год): uBO `filters.txt`, `quick-fixes.txt`, EasyList. Конвертер `adblock-convert.js` (у JavaScriptCore) робить правила WKContentRuleList (ліміти: мережеві 30000, винятки 4000, косметичні за доменом 5000, загальні селектори пачками по 60) і записи скриптлетів. Якщо компіляція падає, запасні спроби: повний набір, мережеві+винятки, перші 10000+1000.
- **Скриптлети** (`adblock-engine.js`, дані в `window.__mxSL`): set/set-constant, json-prune, json-prune-fetch-response, json-prune-xhr-response, trusted-replace-xhr/fetch-response, trusted-rpfr, nano-stb, nostif/no-setTimeout-if/setTimeout-defuser, aopr/aopw. Важливо: кілька `set` для однієї голови (`ytInitialPlayerResponse.*`) не повинні перезаписувати один одного (реєстр `setter.__mx`).
- **Автооновлення власних файлів** (`adblock-youtube.js`, `adblock-engine.js`, `adblock-convert.js`, `adblock-rules.json`) з `https://raw.githubusercontent.com/hunt2121/Monix/main/Monix/Resources/` у Application Support/adblock. Перевірка: розмір, маркер `__mxab`, правила мають компілюватись. Нові дані діють після наступного запуску.
- `adblock-rules.json`: 32 правила (29 рекламних хостів + 3 шляхи YouTube).
- Ризики: YouTube змінює антиблокування; SSAI-реклама не прибирається; синтаксична помилка у віддаленому скрипті вимикає блокування до виправлення; доступ на запис у `main` фактично керує скриптами на сторінках.

## 5. Іконка
- Liquid Glass: `Monix/AppIcon.icon` (шар `Assets/monitor.svg`, градієнт зліва направо #4EA1FF→#9B7BFF, фон #101734→#2B1B6E). У `project.yml`: `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`, `.icon` додано в ресурси явно (без цього збірка 19 взяла старий `AppIcon`).
- Збірки 19–21 не взяли `.icon`: `actool` шукав іконку з назвою `AppIcon`, тому файл названо `AppIcon.icon`, а старий набір видалено. Збірка 22 (IPA 2,66 МБ) містить `AppIcon.iconstack` з варіантами світла/темряви/тонування; вигляд на пристрої ще не перевірено. iOS 17 показує звичайну іконку, скло лише на iOS 26.

## 6. Як перевіряти збірку
- Запуск: `gh api -X POST repos/hunt2121/Monix/actions/workflows/build.yml/dispatches -f ref=main`.
- Реліз брати лише за тегом `ipa-<run_number>` (`releases/tags/ipa-N`), не `releases[0]`. Файл: `-H "Accept: application/octet-stream" repos/.../releases/assets/<id>`.
- Розмір IPA і вміст: `unzip -p … Payload/Monix.app/Monix | strings | grep`.
- Пріоритет: GitHub лише через `gh api` REST (GraphQL заблокований).

## 7. Не перевірено на пристрої (станом на запис)
Блокування реклами зі списками, обгортка пропуску реклами, картинка після виходу з повного екрана, стандартний повний екран відео, іконка Liquid Glass.

## 8. Правила ведення
Усі правила сесій (гілка, коміти, збірки, замок дизайну 🔒/🔓, журнал) у `CLAUDE.md`. Кожна зміна рушія додається в цей файл у тому ж коміті.

## 9. Іконка: колір (14.12)
Скло було занадто темне й без контрасту (синьо-фіолетовий на темно-синьому). Автор обрав варіант «З»: фон дуже темно-сірий, градієнт монітора з п'яти кольорів (жовтий → фіолетовий). Закладено в `AppIcon.icon`; на пристрої ще не перевірено.

## 10. Напис MONIX на головній (14.12)
За 🔓 автора: заголовок екрана керування (`ControlScreen.swift`) тепер «MONIX» великими літерами з градієнтом як на іконці (жовтий → помаранчевий → червоний → пурпурний → фіолетовий, зліва направо). Розмір шрифта й відступи не змінено. Знімок замка оновлено. На пристрої не перевірено.

## 11. Іконка: світла й темна теми (14.12)
У `AppIcon.icon` додано варіанти за темою: світла (фон #FFFFFF, трохи насиченіший градієнт, `Assets/monitor-light.svg`) і темна (фон #1C1C1F, `Assets/monitor-dark.svg`), через `fill-specializations` та `image-name-specializations`. Формат записано вручну, збіркою ще не перевірено: якщо впаде, дивитися помилку actool у журналі. Тонований режим система робить сама.

## 12. Журнал збірок і уроки (14.12)
- ipa-18 (be952ad): остання перевірена автором; повний екран і вихід працюють.
- ipa-19 (e17e798), ipa-20 (3492dd7): іконка Liquid Glass не потрапила в IPA (лишився старий `AppIcon` з «М», розмір 1 451 900 Б). Причини: `.icon` не був доданий у ресурси, потім `actool` шукав іконку саме з назвою `AppIcon`.
- ipa-21 (9eae614): впала: `error: None of the input catalogs contained a matching stickers icon set, app icon set, or icon stack named "AppIcon"`.
- ipa-22 (cdd2af7): ок, IPA 2,66 МБ, в `Assets.car` є `AppIcon.iconstack` (варіанти світла/темряви/тонування). Автору сподобалась, але скло темне й без контрасту.
- ipa-23: іконка за темами (світла біла, темна дуже темно-сіра, градієнт жовтий→фіолетовий), заголовок «MONIX» з градієнтом, блокування реклами, виправлення картинки після виходу з повного екрана.
- Урок: файл `.icon` має називатися так само, як `ASSETCATALOG_COMPILER_APPICON_NAME` (тут `AppIcon`), у `project.yml` він додається в ресурси явно (`buildPhase: resources`) і виключається з основних джерел.
- Урок: `build.yml` показує лише хвіст журналу; рядки про іконку виводяться з повного `build.log` (`grep actool|icon`). При падінні читати job logs: `gh api repos/hunt2121/Monix/actions/jobs/<id>/logs`.
- Урок: Liquid Glass на Linux показати неможливо; мокапи скла лише імітація. Справжній вигляд видно тільки на iOS 26 (на iOS 17 звичайна іконка).

## 13. Дизайн, затверджений автором
- Іконка: монітор (значок `MXIconKind.display` із `Icons.swift`, без літери «М»), градієнт жовтий #FFE066 → помаранчевий #FF8A1F → червоний #FF3D5A → пурпурний #C24DFF → фіолетовий #7B5CFF зліва направо. Світла тема: фон білий, градієнт трохи насиченіший (#FFC700, #FF7A00, #FF2D55, #B83DF0, #6B4CFF). Темна: фон дуже темно-сірий (#1C1C1F). Автор не хоче зовсім чорного й зовсім білого, але світлу вирішив залишити білою.
- Заголовок на екрані керування: «MONIX» великими літерами, шрифт 34 bold, градієнт як на іконці (за 🔓 автора, 947732b).
- Усі подальші зміни дизайну: спершу мокап, зміна 🔒-файлів лише за 🔓, потім запис у цей файл.

## 14. Що перевірити на пристрої (очікує відповіді автора)
Блокування реклами (YouTube та інші сайти), пропуск реклами, картинка після виходу з повного екрана, повний екран стандартного відео, іконка в обох темах, напис «MONIX» з градієнтом.

## 15. Іконка: товщі контури (14.12)
По запиту автора товщина контуру монітора збільшена в 1,5 раза (з 56 до 84 px з 1024) в `monitor-light.svg` і `monitor-dark.svg`. Габарити зовнішнього краю виросли на 14 px з кожного боку. Не збирали, на пристрої не перевірено; якщо не подобається, повернути 56.

## 16. Очікує 🔓
Прибрати ефект скла з кнопок «Клік» і «Правий клік» і додати тонку обводку: кнопки в `ControlScreen.swift` (рядки з `button("Клік", 0)`) і `Theme.swift` (`glassEffect`). Обидва файли 🔒, чекаємо 🔓 від автора.
