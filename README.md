# Чемпионат · Автовокзал

Рабочая папка новой версии головоломки для ОС Аврора. Готов [портретный эскиз первого рейса](docs/sketches/first-dispatch.png). Первая проверка для игрока — выбрать автобус по расположению на парковке. [Бриф](docs/BRIEF.md) · [План по карточкам](docs/PLAN.md) · [Условия кейса](docs/Кейс_Автовокзал_ИТ-лаборатория.md)

## Запуск и сборка

Игровая сцена новой версии появится на этапе 04. Проект будет храниться в `game/`, исходные ассеты в `assets/`, экспорт для Авроры в `builds/mobile/`. Для конкурсных пакетов используем сборку Godot 4.4 из [инструкции ПМиФИ](https://wiki.pmifi.ru/guides/godot-aurora) и [шаблон CI/CD организаторов в GitVerse](https://gitverse.ru/pmifi/godot-aurora-build-ci-cd). Команды запуска и экспорта будут зафиксированы при проверке первой сцены.

## Предыдущие версии

- [Снимок «Автовокзала 55»](archives/Avtovokzal55-prototype.zip) содержит редактировавшийся проект, материалы упаковки, тесты, документацию и исходный `Avtovokzal55-updated.zip`. Для просмотра распакуйте в отдельную папку, откройте `game/project.godot`. Локальный промежуточный экспорт на VPS — `builds/mobile/archive/Avtovokzal55-test.pck`. RPM игры на момент архивации отсутствовал.
- «Два течения» доступны в [релизе для Windows](https://github.com/Loadtrack/game-championship-24h/releases/tag/v0.1.0-prototype). Полный снимок на VPS — `builds/desktop/archive/DvaTecheniya-complete.zip`.

## Работа команды

Текущий статус и ближайшая карточка находятся в [брифе](docs/BRIEF.md), решения — в [журнале](docs/CHANGELOG.md). На VPS таймер сохраняет изменения ветки main в приватный Git. Оригиналы заметок лежат в docs, заявки Telegram — в docs/tasks. [Инструкция для Telegram](docs/TELEGRAM.md)
