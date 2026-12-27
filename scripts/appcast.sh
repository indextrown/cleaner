#!/bin/zsh
# DMG가 든 폴더에 서명한 appcast.xml을 만든다: appcast.sh <버전> <폴더> <Sparkle 도구 폴더>
set -euo pipefail
cd "${0:A:h}/.."
: "${SPARKLE_PRIVATE_KEY:?}"
version=$1 feed=$2 tools=$3
cp "docs/releases/$version.md" "$feed/Cleaner.md"
print -r -- "$SPARKLE_PRIVATE_KEY" | "$tools/generate_appcast" --ed-key-file - --embed-release-notes \
  --download-url-prefix "https://github.com/indextrown/cleaner/releases/download/v$version/" \
  --link "https://github.com/indextrown/cleaner" "$feed"
rm -f "$feed/Cleaner.md"
# 열쇠가 앱에 든 공개 열쇠와 짝이 아니면 Sparkle은 서명을 빼고 넘어간다. 그런 목록은 내보내지 않는다.
grep -q 'sparkle:edSignature=' "$feed/appcast.xml" || { echo "업데이트 서명이 없습니다. SPARKLE_PRIVATE_KEY를 확인하세요"; exit 1; }
