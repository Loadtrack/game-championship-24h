# Предварительный аудит

Дата: 2026-12-04

## Материалы
- Получен и изучен PDF «Автовокзал» (4 страницы).
- В текущей рабочей области исходники Godot, Aurora SDK, export templates и репозиторий организаторов отсутствуют.
- Локальная среда текущего сеанса: Git и CMake обнаружены; Godot, rpm, rpmbuild, Docker и Podman не обнаружены.
- Заявленные пользователем Godot 4.4.1 AuroraOS и Aurora SDK 5.2.1 относятся к его Windows/WSL2, но бинарники и конфигурации для независимой проверки не приложены.

## Внешние материалы, изученные для ориентира
- Официальная инструкция Aurora OS 5.2.0 по экспорту Godot: https://developer.auroraos.ru/doc/5.2.0/software_development/guides/port_apps/godot_export
- Общественный RPM-шаблон: https://github.com/savegame/auroraos-godot-rpm-template
- В README шаблона перечислены generate.sh, template.spec.in, template.desktop.in, icons и doc; описаны sfdk/mb2, ARM targets, подпись и rpm-validator.
- Репозиторий сообщества не содержит в корне видимых файлов pipeline CI/CD; это не подтверждает наличие CI/CD организаторов.
- Сетевая попытка получить Git-репозитории из текущего контейнера завершилась DNS failure.

## Не подтверждено
- Точная версия/commit кастомного Godot и совместимость экспортных шаблонов.
- Реальные target names в установленном Aurora SDK 5.2.1.
- CI provider, pipeline variables, секреты и job definitions организаторов.
- RPM package metadata, подпись, установка и запуск на ARM-устройстве.
- Физическое сенсорное тестирование и FPS на устройстве.

Никакие исходные файлы RPM/CI шаблонов не заменялись и не удалялись: в рабочую область они не были предоставлены.
