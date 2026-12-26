#!/bin/bash
set -euo pipefail
project=$(cd "$(dirname "$0")" && pwd)
scratch=$(mktemp -d -t TideBottleBuild)
trap 'rm -rf "$scratch"' EXIT
cache="$scratch/modules"
mkdir -p "$cache"
core=("$project/Sources/Localization.swift" "$project/Sources/Tide.swift" "$project/Sources/TideTiming.swift" "$project/Sources/WindowRules.swift")
test_bundle="$scratch/TideTests.app/Contents"
mkdir -p "$test_bundle/MacOS"
ditto "$project/Localizations" "$test_bundle/Resources"
cp "$project/Info.plist" "$test_bundle/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleExecutable TideTests' -c 'Set :CFBundleIdentifier local.tidebottle.tests' "$test_bundle/Info.plist"
xcrun swiftc -swift-version 5 -module-cache-path "$cache" "${core[@]}" "$project"/Tests/*.swift -o "$test_bundle/MacOS/TideTests"
for language in en zh-Hans; do
    "$test_bundle/MacOS/TideTests" -AppleLanguages "($language)" --expect-language "$language"
done
xcrun swiftc -swift-version 5 -module-cache-path "$cache" "${core[@]}" "$project/Sources/Artwork.swift" "$project/Sources/FishTurn.swift" "$project/Sources/PetAssets.swift" "$project/Sources/BubblePlay.swift" "$project/Sources/BottleOverflow.swift" "$project/Sources/MouthSplash.swift" "$project/Sources/PetDrawing.swift" "$project/Tools/MakeIcon.swift" -o "$scratch/make-icon"
"$scratch/make-icon" "$scratch/TideBottle.icns" "$project/Resources"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -O -target "$arch-apple-macosx13.0" -module-cache-path "$cache" "$project"/Sources/*.swift -o "$scratch/TideBottle-$arch"
done
bundle="$scratch/桌角潮汐瓶.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
/usr/bin/lipo -create "$scratch/TideBottle-arm64" "$scratch/TideBottle-x86_64" -output "$bundle/Contents/MacOS/TideBottle"
install -m 644 "$project/Info.plist" "$bundle/Contents/Info.plist"
install -m 644 "$project/LICENSE" "$bundle/Contents/Resources/LICENSE"
install -m 644 "$scratch/TideBottle.icns" "$bundle/Contents/Resources/TideBottle.icns"
/usr/bin/ditto "$project/Localizations" "$bundle/Contents/Resources"
/usr/bin/ditto "$project/Resources" "$bundle/Contents/Resources/PetArt"
xcrun swiftc -swift-version 5 -module-cache-path "$cache" "$project/Sources/FishTurn.swift" "$project/Tools/PackFishPoses.swift" -o "$scratch/pack-poses"
"$scratch/pack-poses" "$bundle/Contents/Resources/PetArt"
/usr/bin/codesign --force --sign - "$bundle"
/usr/bin/codesign --verify --strict "$bundle"
output="$project/桌角潮汐瓶.app"
mkdir -p "$output"
/usr/bin/rsync -a --delete-after "$bundle/" "$output/"
/usr/bin/codesign --verify --strict "$output"
echo "Built / 已生成 $output"
