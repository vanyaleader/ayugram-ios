#!/bin/bash
# Подготовка сборки AyuGram Desktop: наш патч, версия SDK, настройка CMake.
set -e
git config --global user.email "you@example.com"
git config --global user.name "Ayu Personal"
if [ -s me/desktop.patch ]; then
  (cd "$TBUILD/tdesktop" && git apply --whitespace=nowarn "$GITHUB_WORKSPACE/me/desktop.patch")
  echo "Наш патч применён"
else
  echo "Патча нет: собираем AyuGram Desktop как есть"
fi
DOCPATH="$TBUILD/tdesktop/docs/building-win.md"
SDK="$(grep "SDK version" "$DOCPATH" | sed -r 's/.*\*\*(.*)\*\* SDK version.*/\1/')"
echo "SDK=$SDK" >> "$GITHUB_ENV"
sed -i '/CMAKE_${lang}_FLAGS_DEBUG_INIT/s/${_Zi}//' "$PROGRAMFILES"/CMake/share/cmake*/Modules/Platform/Windows-MSVC.cmake
