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
cp -R "$root/assets/licenses" "$stage/licenses"
cp "$stage/LICENSE.md" "$stage/licenses/Contest-template-BSD.txt"
spec="$stage/rpm/ru.prirechny.avtovokzal.spec"
# The contest release also ships a native x86_64 player for the Aurora emulator.
sed -i '/armv7hl) template_file=/a\        x86_64) template_file="godot.auroraos.template_release.x86_64" ;;' "$stage/ci/build_rpm.sh"
# For native builds the SDK libraries and license notices live under /usr.
sed -i '/^echo "Target sysroot:/i %ifarch x86_64\nSYSROOT=/\n%endif' "$spec"
# The template's BSD license covers its packaging files. Ship the notices
# alongside the engine and the libraries actually taken from the target SDK.
sed -i 's/^License:.*/License: Other (see included notices)/' "$spec"
cat > "$work/package-notices" <<'SPEC'
notices="%{buildroot}%{_datadir}/%{name}/licenses"
mkdir -p "${notices}"
install -m 0644 "${PROJECT_DIR}"/licenses/*.txt "${notices}/"
install -m 0644 "${SYSROOT}"/usr/share/licenses/freetype-*/FTL.TXT "${notices}/FreeType.txt"
install -m 0644 "${SYSROOT}"/usr/share/licenses/libxkbcommon-*/LICENSE "${notices}/libxkbcommon.txt"

SPEC
awk -v notices="$work/package-notices" '
    /^%files$/ { while ((getline line < notices) > 0) print line }
    { print }
' "$spec" > "$work/final.spec"
mv "$work/final.spec" "$spec"
tar -C "$root/game" --exclude=.godot --exclude=.gitkeep --exclude=export_credentials.cfg -cf - . | tar -C "$stage" -xf -
# Use the ES renderer on Aurora. The desktop GL path of the supplied player
# rotates the final texture on x86_64. The sandbox grants this app its own
# organization/application data directory for saves and logs.
sed -i '/^\[rendering\]$/a gl_compatibility/driver="opengl3_es"\ngl_compatibility/driver.linuxbsd="opengl3_es"' "$stage/project.godot"
sed -i '/^\[application\]$/a config/use_custom_user_dir=true\nconfig/custom_user_dir_name="ru.prirechny/avtovokzal"' "$stage/project.godot"
sed -i 's/^X-Nemo-Application-Type=.*/X-Nemo-Application-Type=generic/' "$stage/rpm/ru.prirechny.avtovokzal.desktop"
for dir in ci certs icons licenses rpm scripts; do
    touch "$stage/$dir/.gdignore"
done
cp "$root/docs/LEVELS.md" "$stage/LEVELS.md"
cat > "$stage/README.md" <<'README'
# Автовокзал · Приречный

Десять рейсов Приречного для ОС Аврора. Коснитесь автобуса, чтобы он выехал по стрелке. Если путь перекрыт, автобус возвращается. Пассажиры садятся по очереди. Найдите на автобусе знак билета: ромб, круг, треугольник или квадрат. Стрелка указывает выезд, на перроне видно, сколько пассажиров ещё поместится. Когда последнее кресло занято, звучит короткий сигнал и автобус уезжает. Кнопка «Со звуком» включает тихий режим. Стоп-линия на парковке отмечает, где перекрыт выезд. После победы кнопка «Следующий рейс» открывает следующую парковку. «Закат» открывает Заводской. В расписании рейсы сгруппированы по городам; «Пересменка» завершает доступный фрагмент. Кнопка «Подсказка» выделяет автобус, после выезда которого останется путь к победе. Из тупика можно отменить ход. После запуска игра продолжает последний рейс. Нажмите номер вверху, чтобы вернуться к любому открытому рейсу. Если закрыть игру во время посадки, при запуске пассажиры уже займут свои места. Выезд по-прежнему можно отменить.

Откройте `project.godot` в Godot `4.4.1-auroraos-4` и нажмите F6 в сцене `dispatch/first_dispatch.tscn` или F5 для запуска проекта. Двенадцать рейсов загружаются из папки `levels`. Структура JSON описана в [формате уровня](LEVELS.md).

Для сборки включите CI/CD в командном репозитории GitVerse из шаблона ПМиФИ. Workflow собирает подписанные RPM для aarch64 и armv7hl и сохраняет их в артефакте `aurora-rpm`. Для локальной проверки в контейнере `hub.omp.ru/public/sdk-build-tools:5.1.3` выполните `sh ci/build_rpm.sh`. Пакеты появятся в `out/`.

Иллюстрация вокзала создана для проекта с помощью OpenAI ImageGen. Поле, пассажиры, автобусы и иконка нарисованы для игры в SVG. Двухнотный сигнал синтезирован для этой игры. OpenAI Codex использован для кода, синтеза сигнала, подготовки уровневой сцены, иллюстраций SVG и автоматических проверок. Используются встроенные шрифты Godot. Сведения об авторах шаблона и его лицензии находятся в `AUTHORS.md` и `LICENSE.md`.
README
mv -T -- "$stage" "$destination"
echo "Проект из конкурсного шаблона: $destination"
