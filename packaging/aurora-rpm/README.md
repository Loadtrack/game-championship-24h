# Ярлык «Автовокзала 55» для Авроры

Файл `template.desktop.in` подготовлен для генератора [auroraos-godot-rpm-template](https://github.com/savegame/auroraos-godot-rpm-template/tree/d5c9603c52b1e78ced669c951d017b2c98435236). При подготовке RPM положите его рядом с `generate.sh` вместо одноимённого входного файла. Генератор подставляет идентификатор приложения и создаёт `rpm/template.desktop`, который устанавливается через spec.

В секции `[X-Aurora-Application]` задано `Orientation=Portrait` для запуска с домашнего экрана. Если используется другой шаблон организаторов, перенесите это поле в устанавливаемый им .desktop. За ориентацию игрового окна отвечает Wayland-бэкенд порта Godot. Параметры игры действуют после запуска проекта; интерфейс мобильного редактора управляется отдельно. [Ориентация приложения в Авроре](https://developer.auroraos.ru/doc/software_development/reference/interface_and_interaction/orientation_behavior)

Готовые RPM игры, официальный CI чемпионата и проверка на устройстве ещё предстоят.
