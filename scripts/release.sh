#!/bin/zsh
# 이 맥의 Xcode 로그인으로 서명하고 공증을 받아 릴리스 초안을 만든다.
# 업데이트 목록은 .github/workflows/release.yml이 저장소 시크릿의 Sparkle 열쇠로 서명해 초안에 붙인다.
#   scripts/release.sh            초안까지 만들기
#   scripts/release.sh --dry-run  서명과 공증만 해 보기
set -euo pipefail
cd "${0:A:h}/.."
dry=${1:-}
[[ -z $dry || $dry == --dry-run ]] || { echo "모르는 옵션: $dry"; exit 1; }
version=$(awk -F'"' '/"MARKETING_VERSION":/ {print $4}' Projects/App/Project.swift)
notes=docs/releases/$version.md
stop() { echo "멈춤: $1"; exit 1; }
[[ -f $notes ]] || stop "$notes 파일이 없습니다"
[[ -f Projects/App/Signing.xcconfig ]] || stop "Projects/App/Signing.xcconfig에 서명 팀을 적어 주세요 (docs/releasing.md 참고)"
if [[ -z $dry ]]; then
  git fetch -q origin main
  [[ -z $(git status --porcelain) && $(git rev-parse HEAD) == $(git rev-parse origin/main) ]] || stop "GitHub의 main과 똑같은 상태에서 실행해 주세요"
  ! gh release view "v$version" >/dev/null 2>&1 || stop "v$version 릴리스가 이미 있습니다"
fi
out=build/release/$version archive=build/Cleaner.xcarchive
rm -rf "$out" "$archive"; mkdir -p "$out/app" "$out/dmg"

echo "1/4 빌드 $version"
mise exec -- tuist generate --no-open >"$out/tuist.log" 2>&1 || { tail -20 "$out/tuist.log"; exit 1; }
xcodebuild -workspace Cleaner.xcworkspace -scheme Cleaner -configuration Release -derivedDataPath build/rel \
  -archivePath "$archive" -destination 'generic/platform=macOS' -allowProvisioningUpdates \
  ENABLE_HARDENED_RUNTIME=YES archive -quiet

echo "2/4 애플에 공증 요청"
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist scripts/ExportOptions.plist \
  -exportPath "$out/upload" -allowProvisioningUpdates -quiet >"$out/upload.log" 2>&1 || {
  grep error: "$out/upload.log" || tail -20 "$out/upload.log"
  stop "로그인 오류라면 Xcode > Settings > Accounts에서 다시 로그인해 주세요"
}
for i in {1..90}; do
  xcodebuild -exportNotarizedApp -archivePath "$archive" -exportPath "$out/app" -allowProvisioningUpdates >"$out/notary.log" 2>&1 && break
  [[ $i == 90 ]] && { tail -20 "$out/notary.log"; exit 1; }
  sleep 10
done
app="$out/app/Cleaner.app"
xcrun stapler validate "$app"
spctl --assess --type execute "$app"
codesign --verify --deep --strict "$app"

echo "3/4 DMG"
ditto "$app" "$out/dmg/Cleaner.app"
ln -s /Applications "$out/dmg/Applications"
hdiutil create -volname Cleaner -srcfolder "$out/dmg" -fs HFS+ -format UDZO -ov -quiet "$out/Cleaner.dmg"
[[ -z $dry ]] || { echo "연습 끝: $out/Cleaner.dmg"; exit 0; }

echo "4/4 릴리스 초안과 업데이트 목록"
{ printf '**`Cleaner.dmg`를 내려받아 응용 프로그램 폴더로 옮긴 뒤 여세요.**\n\n'; cat "$notes"; } >"$out/notes.md"
gh release create "v$version" --draft --target "$(git rev-parse HEAD)" --title "Cleaner $version" --notes-file "$out/notes.md" "$out/Cleaner.dmg"
gh workflow run release.yml -f version="$version"
echo "GitHub Actions가 appcast.xml을 초안에 붙입니다: gh run list --workflow release.yml"
echo "appcast.xml이 붙은 뒤 공개해 주세요: gh release edit v$version --draft=false --latest"
