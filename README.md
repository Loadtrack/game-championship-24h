# Автовокзал

![Панорама вокзала в Приречном из игры «Автовокзал»](game/art/terminal.webp)

Перед перроном очередь, а на парковке автобусы перекрыли друг другу выезды. Вы решаете, кого подать первым. Иногда лучший ход — выпустить пустой автобус, чтобы расчистить дорогу тому, чей билет уже в начале очереди.

**[Скачать для Windows x64](https://github.com/Loadtrack/game-championship-24h/releases/download/avtovokzal-v0.22.1/Avtovokzal.exe)** · **[Установить в эмулятор Авроры](https://github.com/Loadtrack/game-championship-24h/releases/download/avtovokzal-v0.22.1/ru.prirechny.avtovokzal-0.22.1-1.x86_64.rpm)** · **[Конкурсные RPM для ARM](https://gitverse.ru/Loadtrack/avtovokzal/releases/download/v0.22.1/aurora-rpm.zip)**

## Три города, тридцать рейсов

| Приречный · 01–10 | Заводской · 11–20 | Северный · 21–30 |
|:---:|:---:|:---:|
| [![Приречный, рейс «Закат» в эмуляторе Авроры](docs/screenshots/aurora-sunset.png)](docs/screenshots/aurora-sunset.png) | [![Подсказка перед выбором между двумя синими автобусами](docs/screenshots/aurora0150-14-hint.png)](docs/screenshots/aurora0150-14-hint.png) | [![Автобусы у перрона во время посадки на финальном рейсе](docs/north-finale/aurora0210-30-board.png)](docs/north-finale/aurora0210-30-board.png) |
| **№10 «Закат»** | **№14 «Парные билеты»** | **№30 «Рейс трёх городов»** |

В Заводском два синих автобуса подходят к первому пассажиру. Второй билет тоже синий, поэтому двухместный может забрать обоих и сразу освободить стоянку. В Северном придётся ещё и заранее расчистить выезд. [Карта всей кампании](docs/CAMPAIGN.md) · [Видео финала на Авроре](https://github.com/Loadtrack/game-championship-24h/releases/download/avtovokzal-v0.21.0/Avtovokzal-0.21.0-Aurora-Finale.mp4)

## Как играть

1. **Коснитесь автобуса** или щёлкните мышью. Он едет по стрелке. Если путь перекрыт, автобус отскочит, а счётчик ходов останется прежним.
2. **Следите за первым билетом.** Пассажиры садятся строго по порядку в автобус своего цвета. У каждого цвета свой знак. Заполненный автобус уезжает и освобождает стоянку.
3. **Отправьте всех пассажиров и освободите парковку.** Если перрон заполнен и первому пассажиру некуда сесть, рейс проигран. Можно отменить ход или вернуться к первому выезду, после которого решатель уже не находит победы. [Пример разбора поражения](docs/QA-LOSS-REVIEW.md)

Победа приносит одну звезду. Ещё по одной дают за прохождение без подсказок и за точные выезды без отмен и отскоков. Игра сохраняет текущую партию и лучший результат каждого рейса. [Как работают подсказки](docs/QA-HINT-EXPLANATION.md)

## После кампании и свои парковки

**Бесконечные рейсы** открываются после победы в финале. Генератор строит новую парковку, а решатель проверяет, можно ли её пройти. Начатый рейс сохраняется целиком, поэтому после перезапуска можно продолжить с того же хода. [Генератор и примеры JSON](docs/generator/README.md) · [Бесконечный режим](docs/endless/README.md)

**Встроенный редактор** открывается из игры. Расставьте автобусы на вкладке «Парковка», задайте очередь на вкладке «Билеты» и нажмите «Проверить». В коротком ролике два автобуса стоят нос к носу. Достаточно повернуть синий вниз, и черновик можно пройти. Испытание сохраняет прогресс кампании и бесконечного рейса. [Видео редактора · 14 секунд](https://github.com/Loadtrack/game-championship-24h/releases/download/avtovokzal-v0.22.0/Avtovokzal-0.22.0-Aurora-Editor.mp4) · [Инструкция](docs/level-editor/README.md)

## Сборка для ОС Аврора · 0.22.1

| Где запускать | Что скачать |
|---|---|
| Устройство с ОС Аврора | Архив с двумя подписанными RPM. Выберите пакет своей архитектуры, `aarch64` или `armv7hl`. [Командная сборка GitVerse №2357081](https://gitverse.ru/Loadtrack/avtovokzal/cicd/2357081) |
| Официальный эмулятор Авроры на ПК | Установите RPM архитектуры `x86_64` в эмулятор. [Скачать RPM](https://github.com/Loadtrack/game-championship-24h/releases/download/avtovokzal-v0.22.1/ru.prirechny.avtovokzal-0.22.1-1.x86_64.rpm) |
| Windows x64 | Автономный EXE с игровыми ресурсами внутри. [Все файлы релиза и контрольные суммы](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.22.1) |

На крупнейшем рейсе №20 в эмуляторе Aurora T1 подписанный x86_64 RPM прошёл три прогона по 30 секунд. Минимумы составили **32, 38 и 31 FPS**. Физическое устройство не тестировалось. Windows EXE проверен под Wine. [Замеры и условия проверки](docs/performance/route20-editor/README.md)

## Запуск из исходников

Откройте `game/project.godot` в конкурсной сборке Godot **4.4.1-auroraos-4** и нажмите **F5**. Игра использует рендерер Compatibility. Для запуска из терминала выполните из корня репозитория следующие команды. [Скачать редактор Godot](https://github.com/savegame/godot/releases/tag/4.4.1-auroraos-4)

```bash
GODOT=/path/to/Godot.linuxbsd.editor.x86_64
"$GODOT" --headless --path game --import
"$GODOT" --path game
```

<details>
<summary><strong>Проверить уровни и собрать игру</strong></summary>

Запустите штатный решатель для всей кампании. Отдельные сценарии расположены в [tools](tools).

```bash
"$GODOT" --headless --path game --script ../tools/check-levels.gd -- --solve
"$GODOT" --headless --fixed-fps 60 --path game --script ../tools/test-first-dispatch.gd
```

Для Windows установите шаблон `windows_release_x86_64.exe` от Godot 4.4.1 stable в каталог шаблонов конкурсного редактора или укажите его в пресете «Windows Desktop». К распространяемой сборке приложите [лицензии](assets/licenses).

```bash
mkdir -p builds/desktop builds/mobile
"$GODOT" --headless --path game --export-release "Windows Desktop" "$PWD/builds/desktop/Avtovokzal.exe"
"$GODOT" --headless --path game --export-pack Linux "$PWD/builds/mobile/Prirechny.pck"
```

Для Авроры скрипт готовит новый каталог из конкурсного шаблона. Для сборки нужны Git и Docker.

```bash
tools/prepare-aurora.sh builds/mobile/aurora-project
docker run --rm -v "$PWD/builds/mobile/aurora-project:/project" -w /project \
  hub.omp.ru/public/sdk-build-tools:5.1.3 sh ci/build_rpm.sh 0.22.1 aarch64 armv7hl x86_64
```

</details>

## Материалы проекта

- **Уровни и разработка.** [Формат уровня](docs/LEVELS.md) · [Первый рейс в JSON](game/levels/01-first-dispatch.json) · [Бриф](docs/BRIEF.md) · [Журнал изменений](docs/CHANGELOG.md)
- **Графика и звук.** Команда подготовила эскиз поля, маршрутные знаки и сигнал отправления. Панорама вокзала создана с OpenAI ImageGen. OpenAI Codex использовался для кода, SVG, синтеза сигнала, упаковки и автоматических проверок. [Эскиз поля](assets/concept/first-dispatch.svg) · [Знаки](assets/concept/route-signs.svg) · [Исходник звука](assets/audio/departure.py)
- **Лицензии.** Используются шрифты Godot и символы DejaVu Sans. В RPM включены также уведомления FreeType, libxkbcommon и конкурсного шаблона. [Тексты лицензий](assets/licenses)
- **Архив чемпионата.** [Прототип «Автовокзал 55»](archives/Avtovokzal55-prototype.zip) · [«Два течения» для Windows](https://github.com/Loadtrack/game-championship-24h/releases/tag/v0.1.0-prototype)
