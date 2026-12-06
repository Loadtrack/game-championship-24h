# Чемпионат · Автовокзал

«Автовокзал» — головоломка для ОС Аврора. В кампании 30 авторских рейсов: по десять в Приречном, Заводском и Северном. «Закат» открывает Заводской, «Последняя смена» — Северный. «Рейс трёх городов» завершает кампанию с любой победной оценкой. На финальном экране видны оценка последней попытки и рекорд рейса; оттуда можно переиграть рейс, открыть расписание или перейти к бесконечным рейсам. Уже заработанный доступ к бесконечным рейсам сохраняется при обновлении. Расписание в верхней строке группирует рейсы по городам и позволяет вернуться к любой открытой парковке, не сбрасывая партию. На уровнях с разной вместимостью число на крыше показывает, сколько пассажиров может взять автобус. Коснитесь корпуса автобуса или щёлкните по нему мышью. Автобус едет по стрелке. Если выезд перекрыт, он отскакивает на своё место. Первым садится пассажир в начале очереди, если его автобус ждёт у перрона. Билет и автобус помечены одинаковой фигурой. Красному соответствует ромб, синему — круг, зелёному — треугольник, сиреневому — квадрат. Знак на крыше всегда расположен прямо, стрелка указывает выезд. У автобуса на перроне видно, сколько кресел занято и сколько пассажиров ещё поместится. «Подсказка» выделяет автобус, после выезда которого можно выиграть, и коротко объясняет выбор. Если из текущей позиции решения нет, игра предлагает отменить ход. «Отменить ход» возвращает на парковку последний выпущенный автобус и восстанавливает очередь и посадку. Отменой можно воспользоваться и после поражения. [Скриншот игры в Linux](docs/screenshots/prirechny-first-route.png) · [Эскиз для показа игроку](docs/sketches/first-dispatch.png) · [Раскадровка с решением](docs/sketches/first-dispatch-storyboard.png)

Игра запоминает последний выбранный рейс и положение автобусов на каждом открытом уровне. Принятый выезд сохраняется сразу. Если закрыть игру во время посадки, при следующем запуске пассажиры уже займут свои места, а полные автобусы уедут. Кнопка «Отменить ход» работает и после перезапуска. [Меню открытых рейсов](docs/screenshots/prirechny-routes.png)

После поражения можно отменить последний ход или выбрать «Разобрать поражение». Разбор показывает первый выезд, после которого уже нельзя выиграть. Просмотр ничего не меняет; возврат отбрасывает ошибочный ход и все последующие, а также сохраняет восстановленную позицию. Эти выезды считаются отменёнными, не подсказанными: звезду за точность в этой попытке уже не получить.

### Звёзды за рейс

- **★ За победу.** До победы звёзды за попытку не начисляются.
- **★ За самостоятельность.** Не получайте подсказок. Сообщение «Пути нет» после запроса подсказки тоже считается.
- **★ За точные выезды.** Выпустите каждый автобус один раз, без отмен и отскоков. На экране победы число выездов включает отменённые; игровой счётчик ходов их не включает. Перекрытый выезд считается отскоком, а не ходом.

Оценка текущей партии показана на экране победы, а лучшая за рейс — в расписании. Можно повторить рейс с нуля: худшая оценка не сбросит рекорд. [Чистая победа](docs/screenshots/rush-hour-clean-320.png) · [Победа после отмены](docs/screenshots/rush-hour-recovered-320.png). После обновления с 0.7.1 открытые рейсы и партии сохраняются. Для уже начатой партии старая версия не записывала подсказки, отмены и отскоки, поэтому за её победу начисляется одна звезда. Повторите рейс для полной оценки.

На рейсе «Закат» подсказка «Квадрат · влево» указывает на автобус в верхнем левом углу. Первый пассажир держит билет с тем же квадратом. [Экран 320 × 640](docs/screenshots/prirechny-phone.png) · [Тот же кадр в оттенках серого](docs/screenshots/prirechny-phone-gray.png)

Полный автобус подаёт двухнотный сигнал перед отправлением. Нажмите «Со звуком» в верхней строке, чтобы включить тихий режим. Игра запомнит выбор. При перекрытом выезде автобус отскакивает, а на границе с препятствием остаётся стоп-линия. [Перекрытый выезд в тихом режиме](docs/screenshots/prirechny-stop-line.png)

## Бесконечные рейсы

После победы на последнем авторском рейсе войдите кнопкой «Бесконечные рейсы» или через строку в расписании. Если доступ уже заработан в прошлой версии, он сохраняется. После победы нажмите «Следующий рейс»; после поражения можно повторить ту же парковку или отменить ход. Начатая парковка и выезды сохраняются отдельно от кампании. [Приёмка и замеры](docs/endless/README.md).

## Редактор рейсов

Кнопка «Редактор» открывает два экрана: «Парковка» и «Билеты». После проверки решаемый черновик можно сыграть по обычным правилам, не меняя звёзды кампании и текущий бесконечный рейс. «Сохранить» записывает один локальный черновик, даже незаконченный. [Инструкция, демонстрация и приёмка](docs/level-editor/README.md).

## Запуск и сборка

В редакторе `4.4.1-auroraos-4` откройте `game/project.godot` и нажмите F5. Из корня репозитория команды ниже импортируют графику, запускают игру, проверяют кампанию и экспортируют PCK. Переменная `GODOT` указывает на исполняемый файл [конкурсного редактора](https://github.com/savegame/godot/releases/tag/4.4.1-auroraos-4).

```bash
GODOT=/path/to/Godot.linuxbsd.editor.x86_64
"$GODOT" --headless --path game --import
"$GODOT" --path game
"$GODOT" --headless --path game --script ../tools/check-levels.gd -- --solve
"$GODOT" --headless --fixed-fps 60 --path game --script ../tools/test-first-dispatch.gd
"$GODOT" --headless --fixed-fps 60 --path game --script ../tools/test-campaign-progress.gd
"$GODOT" --headless --path game --script ../tools/test-city-transition.gd
"$GODOT" --headless --path game --script ../tools/test-factory-timetable.gd
"$GODOT" --headless --path game --script ../tools/test-factory-lines.gd
"$GODOT" --headless --path game --script ../tools/test-factory-chain.gd
"$GODOT" --headless --path game --script ../tools/test-level-format.gd
"$GODOT" --headless --fixed-fps 60 --path game --script ../tools/test-campaign-finale.gd
"$GODOT" --headless --path game --export-pack Linux "$PWD/builds/mobile/Prirechny.pck"
```

**Windows x64.** Скачайте автономный `Avtovokzal.exe` из [релиза 0.22.1 на GitHub](https://github.com/Loadtrack/game-championship-24h/releases/download/avtovokzal-v0.22.1/Avtovokzal.exe). Для пересборки укажите в пресете «Windows Desktop» путь к `windows_release_x86_64.exe` из шаблонов Godot 4.4.1 stable или установите его в каталог шаблонов конкурсного редактора. Выполните `"$GODOT" --headless --path game --export-release "Windows Desktop" "$PWD/builds/desktop/Avtovokzal.exe"`. Пресет встраивает игровые ресурсы в EXE. Для переносимого архива добавьте папку `assets/licenses/`.

**Аврора 0.21.0.** [Подписанные RPM и видео](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.21.0) · [CI](https://github.com/Loadtrack/game-championship-24h/actions/runs/47620353549) · [Рейсы №29–30, финал и приёмка](docs/north-finale/README.md).

**Аврора 0.20.0.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.20.0) · [CI](https://github.com/Loadtrack/game-championship-24h/actions/runs/47619273809) · [Рейсы №27–28 и приёмка](docs/north-recovery/README.md).

**Аврора 0.19.0.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.19.0) · [CI](https://github.com/Loadtrack/game-championship-24h/actions/runs/47618109736) · [Рейсы №25–26 и приёмка](docs/north-clearance/README.md).

**Аврора 0.18.0.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.18.0) · [CI](https://github.com/Loadtrack/game-championship-24h/actions/runs/47616931561) · [Рейсы №23–24 и приёмка](docs/north-shuttles/README.md).

**Аврора 0.17.0.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.17.0) · [CI](https://github.com/Loadtrack/game-championship-24h/actions/runs/47615667053) · [Северный: приёмка и кадры](docs/north/README.md).

**Аврора 0.16.0.** [Подписанные RPM и видео](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.16.0) · [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47614317293) · [Приёмка бесконечного режима](docs/endless/README.md).

**Аврора 0.15.0.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.15.0) · [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47612851492) · [Пояснения к подсказкам и кадры №14](docs/QA-HINT-EXPLANATION.md).

**Аврора 0.14.0.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.14.0) · [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47610286697) · [Разбор поражения №18 и протокол](docs/QA-LOSS-REVIEW.md).

**Аврора 0.13.1.** [Подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.13.1) · [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47608429717) · [Проверка производительности №20](docs/performance/route20-protocol.md) · [Карточка конкурсной подачи](docs/ПОДАЧА-0.13.1.md).

**Аврора 0.13.0.** [Подписанные RPM и видео](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.13.0) · [Сборка GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47606328961) · [Проверка финала и FPS](docs/BRIEF.md#двадцать-рейсов--0130).

**Аврора 0.12.0.** [Скачать подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.12.0) из [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47604518322) · [Протокол проверок](docs/BRIEF.md#цепочка-посадок-и-запасной-выезд--0120).

**Аврора 0.11.0.** [Скачать подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.11.0) из [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47603465254) · [Протокол проверок](docs/BRIEF.md#ранняя-подача-и-два-выезда--0110).

**Аврора 0.10.0.** [Сборка RPM в GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47602509427) · [Протокол проверок](docs/BRIEF.md#эстафета-и-парные-билеты--0100).

**Аврора 0.9.0.** [Скачать RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.9.0) для aarch64, armv7hl и x86_64. Все три пакета взяты из [GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47600322079) и прошли проверку подписи. На официальном эмуляторе x86_64 проверены оба варианта обновления с 0.8.0, два новых рейса на телефоне и расписание на планшете. [Протокол и кадры](docs/BRIEF.md#проверка-на-ос-аврора--090).

**Аврора 0.8.0.** [Скачать подписанные RPM](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.8.0) для aarch64, armv7hl и x86_64. Подписи проверены у всех трёх пакетов из [одного запуска GitHub Actions](https://github.com/Loadtrack/game-championship-24h/actions/runs/47598191495). На официальном эмуляторе (x86_64) подтверждены обновление с 0.7.1 без потери партии и оценки «Часа пик». [Протокол проверки и скриншоты](docs/BRIEF.md#проверка-на-ос-аврора--080).

**Аврора 0.7.1.** В релизе лежат два пакета для устройств (aarch64 и armv7hl), пакет для официального эмулятора (x86_64) и видео первого рейса. Все три RPM взяты из одной сборки GitHub Actions. Подписи проверены в Aurora Build Tools. [Скачать RPM и видео](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.7.1) · [Протокол CI](https://github.com/Loadtrack/game-championship-24h/actions/runs/47538511983)

На телефоне-эмуляторе пройдены все десять рейсов. На «Закате» игровой прогон с семью выездами дал 31–40 FPS за 30 секунд. В профиле планшета проверены подсказка и отмена касанием. [Скриншот планшета](docs/screenshots/aurora-tablet.png) · [Условия и результаты замеров](docs/BRIEF.md#проверка-на-ос-аврора--071)

Для локальной сборки выполните команды ниже из корня репозитория. Первая создаёт новый каталог проекта из закреплённой версии конкурсного шаблона, вторая помещает RPM в его подкаталог `out/`. [Шаблон ПМиФИ](https://gitverse.ru/pmifi/godot-aurora-build-ci-cd) · [Инструкция ПМиФИ](https://wiki.pmifi.ru/guides/godot-aurora)

```bash
tools/prepare-aurora.sh builds/mobile/aurora-project
docker run --rm -v "$PWD/builds/mobile/aurora-project:/project" -w /project hub.omp.ru/public/sdk-build-tools:5.1.3 sh ci/build_rpm.sh 0.13.1 aarch64 armv7hl x86_64
```

В каталоге установленного автономного эмулятора запустите `./bin/adt emulator start`, затем `./bin/adt device deploy --keep-user-data /путь/к/ru.prirechny.avtovokzal-0.13.1-1.x86_64.rpm`. Откройте «Автовокзал» в меню приложений. Для конкурсной сдачи остаётся перенести подготовленный проект в командный репозиторий GitVerse и получить его артефакт `aurora-rpm`. [Официальный эмулятор](https://developer.auroraos.ru/downloads/standalone_emulator/5.2.1.200/linux)

## Уровень и материалы

Рейсы загружаются из отдельных JSON-файлов. В них заданы название, размеры парковки, число мест у перрона, расположение и вместимость автобусов и порядок билетов. Загрузчик указывает файл и причину ошибки. [Первый рейс](game/levels/01-first-dispatch.json) · [Час пик](game/levels/02-rush-hour.json) · [Все 30 рейсов и ключевые развилки](docs/CAMPAIGN.md) · [Формат уровня и проверка черновика](docs/LEVELS.md)

Решатель перебирает свободные выезды в глубину. Каждый пробный выезд воспроизводит посадку и отправление на копии текущей позиции. Для повторяющихся положений сравниваются оставшиеся автобусы, порядок стоянки у перрона, занятые кресла и длина очереди. Найдя путь до победы, игра показывает его первый ход. Поиск выполняется небольшими порциями между кадрами и сбрасывается при ходе, отмене или перезапуске рейса. [Скриншот подсказки](docs/screenshots/prirechny-hint.png)

[Иллюстрация заводской проходной](assets/concept/zavodskoy-gate.svg) — оригинальный SVG; для второго города изменены палитра и ориентир, а цвета и формы маршрутных знаков сохранены. Иллюстрация вокзала создана для проекта с помощью OpenAI ImageGen. Поле, пассажиры и автобусы перенесены в игру из [векторного эскиза команды](assets/concept/first-dispatch.svg). Иконка нарисована для проекта. [Исходный SVG четырёх знаков маршрута](assets/concept/route-signs.svg) Сигнал отправления синтезирован для этой игры. OpenAI Codex использован для кода, подготовки SVG, синтеза сигнала, упаковки и автоматических проверок. [Исходник звука](assets/audio/departure.py) Используются встроенные шрифты Godot и [два символа из DejaVu Sans](assets/licenses/DejaVuStars-LICENSE.txt) для отображения звёзд; стрелки и четыре фигуры редактора собраны из того же DejaVu Sans (`EditorSymbols.ttf`). Уведомления движка и его зависимостей лежат в [assets/licenses](assets/licenses). RPM дополнительно включает уведомления FreeType, libxkbcommon и конкурсного шаблона.

**Генератор для разработчика.** [Команда, примеры JSON и протокол 36 seed](docs/generator/README.md). Предпросмотр запускает обычную сцену в отдельной временной копии; кампания и её сохранения не меняются.

## Предыдущие версии

- [Снимок «Автовокзала 55»](archives/Avtovokzal55-prototype.zip) содержит редактировавшийся проект, материалы упаковки, тесты, документацию и исходный `Avtovokzal55-updated.zip`. Для просмотра распакуйте в отдельную папку, откройте `game/project.godot`. Локальный промежуточный экспорт на VPS — `builds/mobile/archive/Avtovokzal55-test.pck`. RPM игры на момент архивации отсутствовал.
- «Два течения» доступны в [релизе для Windows](https://github.com/Loadtrack/game-championship-24h/releases/tag/v0.1.0-prototype). Полный снимок на VPS — `builds/desktop/archive/DvaTecheniya-complete.zip`.

## Работа команды

Текущий статус и ближайшая карточка находятся в [брифе](docs/BRIEF.md), решения — в [журнале](docs/CHANGELOG.md). На VPS таймер сохраняет изменения ветки main в приватный Git. Оригиналы заметок лежат в docs, заявки Telegram — в docs/tasks. [Инструкция для Telegram](docs/TELEGRAM.md)
