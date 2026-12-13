#!/bin/bash
# Сборка личного Telegram для iPhone. Запускается из .github/workflows/build.yml.
set -euxo pipefail

TELEGRAM_COMMIT=4334a025cfdfcbf10ed5d98d5f07914797e7c19f   # Telegram-iOS 13.5, 30 ноября 2026
SOURCE_DIR=/Users/Shared/telegram-ios
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

# Место на диске
df -h /
sudo rm -rf /Users/runner/Library/Android /usr/local/share/dotnet /Users/runner/.dotnet /Users/runner/.ghcup || true
xcrun simctl delete all || true
df -h /

# Исходники Telegram-iOS
sudo mkdir -p /Users/Shared
sudo chown "$(whoami)" /Users/Shared
rm -rf "$SOURCE_DIR"
git init -q "$SOURCE_DIR"
cd "$SOURCE_DIR"
git remote add origin https://github.com/TelegramMessenger/Telegram-iOS.git
git fetch -q --depth 1 origin "$TELEGRAM_COMMIT"
git checkout -q FETCH_HEAD
git submodule update --init --recursive --depth 1 --jobs 8 || git submodule update --init --recursive --jobs 8

# Наш патч
git apply --verbose "$REPO_DIR/ayu.patch"

# Фейковые профили подписи из репозитория Telegram просрочены (30.10.2026).
# Приложение всё равно переподписывается Sideloadly, поэтому проверку срока отключаем.
python3 - <<'EOF'
p = "build-system/bazel-rules/rules_apple/tools/plisttool/plisttool.py"
s = open(p).read()
old = "if expire and expire < datetime.datetime.now():"
assert old in s, "строка проверки срока не найдена"
s = s.replace(old, "if False and expire and expire < datetime.datetime.now():")
open(p, "w").write(s)
print("Проверка срока профиля отключена")
EOF

# Xcode
XCODE_VERSION=$(python3 -c 'import json;print(json.load(open("versions.json"))["xcode"])')
echo "Нужен Xcode $XCODE_VERSION"
sudo xcode-select -s "/Applications/Xcode_$XCODE_VERSION.app/Contents/Developer"
xcodebuild -version

# Конфигурация с api_id/api_hash из секретов
set +x
python3 - <<'EOF'
import json, os
config = json.load(open("build-system/appstore-configuration.json"))
config["api_id"] = os.environ["TG_API_ID"].strip()
config["api_hash"] = os.environ["TG_API_HASH"].strip()
# Бесплатный Apple ID не даёт прав на iCloud и Siri: без них обращение к этим службам роняет приложение
config["enable_icloud"] = False
config["enable_siri"] = False
json.dump(config, open("build-system/ayu-configuration.json", "w"), indent=2)
EOF
set -x

# Сборка (кэш Bazel сохраняется между запусками и ускоряет повторные сборки)
mkdir -p /Users/Shared/bazel-cache
du -sh /Users/Shared/bazel-cache || true
BUILD_NUMBER=$((30000 + ${GITHUB_RUN_NUMBER:-1}))
python3 build-system/Make/ImportCertificates.py --path build-system/fake-codesigning/certs
python3 -u build-system/Make/Make.py \
  --bazelUserRoot="/private/var/tmp/_bazel_containerhost" \
  --cacheDir=/Users/Shared/bazel-cache \
  build \
  --configurationPath="build-system/ayu-configuration.json" \
  --codesigningInformationPath=build-system/fake-codesigning \
  --configuration=release_arm64 \
  --buildNumber="$BUILD_NUMBER" \
  --outputBuildArtifactsPath=/Users/Shared/artifacts
ls -la /Users/Shared/artifacts
