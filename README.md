# Чемпионат · Автовокзал

«Автовокзал» — головоломка для ОС Аврора. В Приречном два рейса. Первый знакомит с выездом и очередью. После победы кнопка «Следующий рейс» открывает «Час пик» с четырьмя автобусами и тремя местами у перрона. Коснитесь корпуса автобуса или щёлкните по нему мышью. Автобус едет по стрелке. Если выезд перекрыт, он отскакивает на своё место. Первым садится пассажир в начале очереди, если его автобус ждёт у перрона. Ромб и круг дублируют цвет билета. «Подсказка» выделяет автобус, после выезда которого можно выиграть. Если из текущей позиции решения нет, игра предлагает отменить ход. «Отменить ход» возвращает на парковку последний выпущенный автобус и восстанавливает очередь и посадку. Отменой можно воспользоваться и после поражения. [Скриншот игры в Linux](docs/screenshots/prirechny-first-route.png) · [Эскиз для показа игроку](docs/sketches/first-dispatch.png) · [Раскадровка с решением](docs/sketches/first-dispatch-storyboard.png)

## Запуск и сборка

В редакторе `4.4.1-auroraos-4` откройте `game/project.godot` и нажмите F5. Из корня репозитория команды ниже импортируют графику, запускают игру, проверяют оба рейса и экспортируют PCK. Переменная `GODOT` указывает на исполняемый файл [конкурсного редактора](https://github.com/savegame/godot/releases/tag/4.4.1-auroraos-4).

```bash
GODOT=/path/to/Godot.linuxbsd.editor.x86_64
"$GODOT" --headless --path game --import
"$GODOT" --path game
"$GODOT" --headless --path game --script ../tools/check-levels.gd -- --solve
"$GODOT" --headless --path game --script ../tools/test-first-dispatch.gd
"$GODOT" --headless --path game --export-pack Linux "$PWD/builds/mobile/Prirechny.pck"
```

**Windows x64.** Скачайте автономный `Avtovokzal.exe` или компактный ZIP из [релиза 0.3.0 на GitHub](https://github.com/Loadtrack/game-championship-24h/releases/tag/avtovokzal-v0.3.0). Для пересборки укажите в пресете «Windows Desktop» путь к `windows_release_x86_64.exe` из шаблонов Godot 4.4.1 stable или установите его в каталог шаблонов конкурсного редактора. Выполните `"$GODOT" --headless --path game --export-release "Windows Desktop" "$PWD/builds/desktop/Avtovokzal.exe"`. Пресет встраивает игровые ресурсы в EXE. Для переносимого архива добавьте папку `assets/licenses/`.

**Аврора.** Скрипт ниже собирает в новом каталоге исходники игры, ярлык с портретной ориентацией, иконки и закреплённую версию [шаблона ПМиФИ](https://gitverse.ru/pmifi/godot-aurora-build-ci-cd). Второй командой можно повторить локальную сборку в SDK. Для конкурсной сдачи нужен командный репозиторий из шаблона и артефакт `aurora-rpm` его последней успешной сборки. [Инструкция ПМиФИ](https://wiki.pmifi.ru/guides/godot-aurora)

```bash
tools/prepare-aurora.sh builds/mobile/aurora-project
docker run --rm -v "$PWD/builds/mobile/aurora-project:/project" -w /project hub.omp.ru/public/sdk-build-tools:5.1.3 sh ci/build_rpm.sh 0.3.0
```

Для версии 0.3.0 локальные подписанные пакеты лежат в `builds/mobile/aurora-v0.3.0/out/`. При сборке командами выше пакеты появятся в `builds/mobile/aurora-project/out/`. На подходящей цели ОС Аврора в режиме разработчика устанавливают RPM своей архитектуры. Подписи проверены в Aurora Build Tools командой `rpmsign-external verify out/*.rpm`. Прогоны на эмуляторе и физическом сенсорном устройстве ещё предстоят.

## Уровень и материалы

Рейсы загружаются из отдельных JSON-файлов. В них заданы название, размеры парковки, число мест у перрона, расположение и вместимость автобусов и порядок билетов. Загрузчик указывает файл и причину ошибки. [Первый рейс](game/levels/01-first-dispatch.json) · [Час пик](game/levels/02-rush-hour.json) · [Формат уровня и проверка черновика](docs/LEVELS.md)

Решатель перебирает свободные выезды в глубину. Каждый пробный выезд воспроизводит посадку и отправление на копии текущей позиции. Для повторяющихся положений сравниваются оставшиеся автобусы, порядок стоянки у перрона, занятые кресла и длина очереди. Найдя путь до победы, игра показывает его первый ход. Поиск выполняется небольшими порциями между кадрами и сбрасывается при ходе, отмене или перезапуске рейса. [Скриншот подсказки](docs/screenshots/prirechny-hint.png)

Иллюстрация вокзала создана для проекта с помощью OpenAI ImageGen. Поле, пассажиры и автобусы перенесены в игру из [векторного эскиза команды](assets/concept/first-dispatch.svg). Иконка нарисована для проекта. OpenAI Codex использован для кода, подготовки SVG, упаковки и автоматических проверок. Используются встроенные шрифты Godot. Уведомления движка и его зависимостей лежат в [assets/licenses](assets/licenses). RPM дополнительно включает уведомления FreeType, libxkbcommon и конкурсного шаблона.

## Предыдущие версии

- [Снимок «Автовокзала 55»](archives/Avtovokzal55-prototype.zip) содержит редактировавшийся проект, материалы упаковки, тесты, документацию и исходный `Avtovokzal55-updated.zip`. Для просмотра распакуйте в отдельную папку, откройте `game/project.godot`. Локальный промежуточный экспорт на VPS — `builds/mobile/archive/Avtovokzal55-test.pck`. RPM игры на момент архивации отсутствовал.
- «Два течения» доступны в [релизе для Windows](https://github.com/Loadtrack/game-championship-24h/releases/tag/v0.1.0-prototype). Полный снимок на VPS — `builds/desktop/archive/DvaTecheniya-complete.zip`.

## Работа команды

Текущий статус и ближайшая карточка находятся в [брифе](docs/BRIEF.md), решения — в [журнале](docs/CHANGELOG.md). На VPS таймер сохраняет изменения ветки main в приватный Git. Оригиналы заметок лежат в docs, заявки Telegram — в docs/tasks. [Инструкция для Telegram](docs/TELEGRAM.md)
