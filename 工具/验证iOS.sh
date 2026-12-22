#!/bin/bash
# Usage on macOS: bash 工具/验证iOS.sh [iPhone simulator UDID]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
[[ "$(uname -s)" == Darwin ]] || { echo '需要 macOS 和 Xcode'; exit 2; }
xcodebuild -version
out="$(mktemp -d "${TMPDIR:-/tmp}/GoldenAge.XXXXXXXX")"
echo "验收副本、构建日志和测试结果在 $out"
mkdir -p "$out/iOS" "$out/Packages"
# Build a fresh copy. Leave the original project, local signing settings and old results intact.
ditto iOS/GoldenAge "$out/iOS/GoldenAge"
ditto iOS/CourseIsland "$out/iOS/CourseIsland"
ditto iOS/GoldenAgeUITests "$out/iOS/GoldenAgeUITests"
ditto iOS/GoldenAge.xcodeproj "$out/iOS/GoldenAge.xcodeproj"
mkdir "$out/Packages/JinnianCore"
for item in Sources Tests Package.swift Package@swift-6.swift; do
    ditto "Packages/JinnianCore/$item" "$out/Packages/JinnianCore/$item"
done
cd "$out"
plutil -lint iOS/GoldenAge/PrivacyInfo.xcprivacy iOS/GoldenAge/Info.plist iOS/CourseIsland/Info.plist
plutil -lint iOS/GoldenAge.xcodeproj/project.pbxproj
swift test --package-path Packages/JinnianCore 2>&1 | tee "$out/Core.log"
destination="${1:-}"
if [[ -z "$destination" ]]; then
    destination="$(xcrun simctl list devices available | awk -F '[()]' '/^-- iOS / {split($1,v," "); ok=(v[3]+0>=17); next} /^-- /{ok=0} ok && /iPhone/ {for(i=2;i<=NF;i++) if(length($i)==36) {if (!seen++) print $i}}')"
fi
[[ -n "$destination" ]] || { echo "请在 Xcode 安装 iOS 17 以上 iPhone 模拟器运行时"; exit 2; }
echo "iPhone Simulator $destination"
xcodebuild -project iOS/GoldenAge.xcodeproj -scheme GoldenAge -configuration Debug \
  -destination "platform=iOS Simulator,id=$destination" -derivedDataPath "$out/DerivedData" \
  -resultBundlePath "$out/GoldenAge.xcresult" test 2>&1 | tee "$out/iOS.log"
echo "验收完成，日志保存在 $out"
