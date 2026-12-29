# Minimal Outfits — нативный мод для Tequila

[English](README.md) | **Русский**

Нативный мод для Tequila и Game VI (`1.0.2.1`), который одной клавишей переключает Джейсона и Лусию между одетым и раздетым состоянием. Мод оформлен как нативная `.dll` для папки `mods` Tequila и несёт собственный VISE Luau runtime внутри папки мода.

> Неофициальный фанатский мод для одиночной игры. Не связан с Rockstar Games и Take-Two Interactive. Файлы игры в репозиторий не входят.

## Возможности

- **F12 переключает протагонистов** — Джейсон и Лусия (игрок и напарник) раздеваются или одеваются вместе.
- **Раздевание NPC отключено** — затрагиваются только два протагониста.
- **Аксессуары остаются** — кобура, очки/shades/goggles, кепки/шляпы/шлемы/банданы, маски, наушники, бронежилеты и броня, часы, браслеты, ожерелья, кольца и украшения никогда не снимаются.
- **Полное раздевание** — носки, обувь, рубашки, штаны, бельё и т.д. снимаются; «якорный» предмет одежды не оставляется.
- **Повторное одевание игрой обрабатывается** — если Game снова надевает стандартные рубашку/штаны (например, при надевании очков или наушников на голого персонажа), watchdog снимает эту одежду и не трогает защищённые аксессуары.
- **Безопасное восстановление** — одежда собирается заново, `PERSCHAR` синхронизируется, а guard-снимок позволяет восстановить пропавшие вещи при следующем запуске, если игра закрылась до сохранения.
- **Безопасность при смене персонажа** — F12 и watchdog игнорируют кадры смены Джейсона и Лусии, а восстановление проверяет реальное соответствие педа и персонажа.
- **Нативная точка входа для Tequila** — `MinimalOutfits.dll` загружается нативным загрузчиком Tequila и запускает встроенный VISE runtime из `mods\MinimalOutfits\`.

## Управление

| Клавиша | Действие |
| --- | --- |
| **F12** | Если персонажи одеты — раздеть Джейсона и Лусию. Если раздеты — вернуть одежду и выключить режим. |

Работает только обычная **F12**. `Shift+F12`, `Ctrl+F12`, `Alt+F12` и `F11` отключены. F12 игнорируется во время смены Джейсона и Лусии.

## Требования

- Windows 10/11 x64.
- Game VI PC сборки **1.0.2.1**.
- **Tequila 0.8.0 или новее** (проверено на Tequila 0.8.0, classic-движок).
- Лицензионная копия игры. Только одиночный режим.

## Установка

1. Скачайте ZIP последнего релиза или соберите пакет из исходников (см. ниже).
2. Скопируйте **и DLL, и папку** в `mods` Tequila (например, `X:\Games\tequila\mods\`):

   ```text
   MinimalOutfits.dll
   MinimalOutfits\
   ```

   Папка `MinimalOutfits` — обязательная рабочая часть мода. Один DLL без неё не работает.
3. Откройте **Tequila Launcher → Mods**, нажмите **Refresh** и убедитесь, что `MinimalOutfits.dll` включён.
4. Запустите игру через Tequila и нажмите **F12** в свободном режиме.

Если F12 используется ReShade или другим оверлеем для скриншотов, переназначьте клавишу там.

## Сборка из исходников

Что нужно:

- Windows PowerShell 5.1+
- Visual Studio 2022 Build Tools с toolchain **MSVC v143 x64**
- Интернет при первой сборке (скачивается официальный VISE 1.1.0 runner bundle)

Запустите из корня репозитория:

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

или дважды щёлкните `build.cmd`.

Скрипт:

1. Скачивает `VISE-Runner-Bundle-1.1.0-windows-x64.zip` из официального релиза VISE и сверяет SHA-256.
2. Компилирует `src\MinimalOutfits.cpp` в `dist\MinimalOutfits.dll` через MSVC.
3. Собирает готовый пакет:

   ```text
   dist\
     MinimalOutfits.dll
     MinimalOutfits\
       vise_core.dll
       ViceHook.dll
       vise-bundle.json
       vise.ini
       profiles\
       plugins\vise-luau.asi
       scripts\minimal_outfits.luau
       scripts\lib\npc_director.luau
       scripts\lib\world_nav.luau
   ```

Параметры: `-Clean` — пересобрать с нуля, `-SkipDownload` — использовать уже скачанный VISE из `.cache\`.

## Структура репозитория

```text
.
├── src\MinimalOutfits.cpp          Исходник нативного загрузчика Tequila
├── scripts\
│   ├── minimal_outfits.luau        Логика мода (VISE Luau)
│   └── lib\
│       ├── npc_director.luau       Библиотека VISE Luau
│       └── world_nav.luau          Библиотека VISE Luau
├── runtime\
│   └── vise.ini                    Конфигурация VISE runtime
├── build.ps1 / build.cmd           Скрипт сборки
├── README.md / README.ru.md
├── NOTICE.md                       Уведомления третьих сторон
└── LICENSE                         MIT
```

## Как это работает

`MinimalOutfits.dll` — небольшая нативная DLL. Когда Tequila загружает её из `mods\`, она запускает рабочий поток, загружает `vise_core.dll` из `mods\MinimalOutfits\` и вызывает `vise_core_bootstrap`. VISE загружает `plugins\vise-luau.asi` и запускает `scripts\minimal_outfits.luau`.

Luau-скрипт:

- читает текущий outfit протагониста и данные категорий надетых kit'ов;
- снимает только незащищённую одежду напрямую через `PED::_REMOVE_OUTFIT_KIT_FROM_PED`;
- не пересобирает outfit-коллекцию при раздевании, поэтому нет старого цикла повторного применения и артефактов на лице;
- восстанавливает одежду, копируя текущий вид, добавляя сохранённые kit'ы и применяя коллекцию один раз;
- синхронизирует `PERSCHAR` из восстановленного педа через `PERSCHAR::_UPDATE_PERSCHAR_FROM_PED`;
- хранит снятые kit'ы в guard-снимке (`scripts\.data\minimal_outfits.json`), чтобы при следующем запуске восстановить пропавшие вещи, если игра закрылась до сохранения.

## Логи и диагностика

После запуска через Tequila проверьте:

- `mods\MinimalOutfits\loader.log` — статус загрузки DLL. Ожидается:
  ```text
  loader: vise_core.dll loaded
  loader: vise_core_bootstrap returned 1
  ```
- `mods\MinimalOutfits\vise.log` — лог VISE. Ожидаемые строки:
  ```text
  vise_core bootstrap started; version=1.1.0
  matched target image: build='1.0.2.1'
  loaded plugin 'vise-luau.asi'
  minimal_outfits v3.7 protag-only-r13 cargado OK
  ```

Если `vise.log` остаётся на «waiting for a game image» или `loader.log` содержит ошибку, возможно, Tequila запущена в режиме **Experimental Native PC renderer**, а не classic. Приложите оба лога при создании issue.

### Напоминание о сохранении

F12 восстанавливает персонажа в памяти. Если закрыть игру до следующего автосохранения или ручного сохранения, на диске может остаться разделое состояние. Guard-снимок автоматически вернёт пропавшую одежду при следующем запуске; после восстановления дождитесь автосохранения или сохранитесь вручную. В игре показывается напоминание.

## Ограничения

- При надевании аксессуара на полностью голого персонажа GTA может на мгновение вернуть стандартные рубашку/штаны; watchdog снимает их примерно за полсекунды.
- Раздевание NPC, спавн превью и реакции NPC в эту сборку не входят.
- Только одиночная игра. Не используйте в онлайн-режимах.
- Нативный загрузчик рассчитан на classic-движок Tequila; совместимость с Native PC renderer не гарантируется.

## Благодарности

- **ProBaishok** — оригинальный [Minimal Outfits](https://gitlab.com/probaishok/gta6-minimal-outfits) (MIT).
- **letilav0 и участники VISE** — [VISE](https://github.com/letilav0/VISE) runtime и Luau-библиотеки (MIT).
- **recompdev и участники Tequila** — [Tequila](https://github.com/recompdev/tequila), лаунчер и загрузчик нативных модов.

Подробности лицензий — в [NOTICE.md](NOTICE.md).

## Лицензия

MIT. См. [LICENSE](LICENSE).
