#!/usr/bin/env bash
# Assemble the contest template and game in a new directory.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
destination=${1:-"$root/builds/mobile/aurora-project"}
template_url=https://gitverse.ru/pmifi/godot-aurora-build-ci-cd.git
revision=fdc9d903bbdcb9e8e6d3cb8f3c6ea372d5a36606
if [[ -e "$destination" ]]; then
    echo "Каталог уже существует: $destination" >&2
    exit 1
fi

mkdir -p "$(dirname "$destination")"
work=$(mktemp -d "$(dirname "$destination")/.aurora-stage.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
stage="$work/project"
mkdir "$stage"
git init -q "$work/template"
git -C "$work/template" fetch --quiet --depth=1 "$template_url" "$revision"
git -C "$work/template" archive "$revision" .gitverse .gitignore ci certs rpm scripts LICENSE.md AUTHORS.md | tar -x -C "$stage"
bash "$stage/scripts/rename-package.sh" --organization ru.prirechny --app-name avtovokzal \
    --name "Avtovokzal" --name-ru "Автовокзал" --summary "Prirechny bus station puzzle" --yes
rm -rf -- "$stage/.rename-backup"
cat >> "$stage/rpm/ru.prirechny.avtovokzal.desktop" <<'DESKTOP'

[X-Aurora-Application]
Orientation=Portrait
DESKTOP
cp -R "$root/assets/aurora-icons" "$stage/icons"
tar -C "$root/game" --exclude=.godot --exclude=.gitkeep --exclude=export_credentials.cfg -cf - . | tar -C "$stage" -xf -
for dir in ci certs icons rpm scripts; do
    touch "$stage/$dir/.gdignore"
done
cat > "$stage/README.md" <<'README'
# Автовокзал · Приречный

Первый уровень головоломки для ОС Аврора. Коснитесь автобуса, чтобы он выехал по стрелке. Если путь перекрыт, автобус возвращается. Пассажиры садятся по очереди, цвет и знак билета совпадают с маршрутом. Полный автобус уезжает. После победы кнопка «Повторить рейс» возвращает исходную позицию.

Откройте `project.godot` в Godot `4.4.1-auroraos-4` и нажмите F6 в сцене `dispatch/first_dispatch.tscn` или F5 для запуска проекта. Первый рейс задан в `dispatch/first_route.gd`. Формат кампании JSON запланирован для следующих уровней.

Для сборки включите CI/CD в командном репозитории GitVerse из шаблона ПМиФИ. Workflow собирает подписанные RPM для aarch64 и armv7hl и сохраняет их в артефакте `aurora-rpm`. Для локальной проверки в контейнере `hub.omp.ru/public/sdk-build-tools:5.1.3` выполните `sh ci/build_rpm.sh`. Пакеты появятся в `out/`.

Иллюстрация вокзала создана для проекта с помощью OpenAI ImageGen. Поле, пассажиры, автобусы и иконка нарисованы для игры в SVG. OpenAI Codex использован для кода, подготовки уровневой сцены, иллюстраций SVG и автоматических проверок. Используются встроенные шрифты Godot. Сведения об авторах шаблона и его лицензии находятся в `AUTHORS.md` и `LICENSE.md`.
README
mv -T -- "$stage" "$destination"
echo "Проект из конкурсного шаблона: $destination"
