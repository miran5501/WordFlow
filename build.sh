#!/bin/bash
set -euo pipefail
variant=$1
case "$variant" in
  Basic) flag=BASIC ;;
  Group) flag=GROUP_PROBE ;;
  *) exit 2 ;;
esac
dir="$PWD/Derived/$variant"
trap 'grep -E "error:" build.log | head -30 | sed "s/^/::error::/" || true' ERR
xcodebuild -project WordFlow.xcodeproj -scheme WordFlow -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$dir" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  SWIFT_ACTIVE_COMPILATION_CONDITIONS="$flag" build 2>&1 | tee build.log
mkdir -p "$dir/Payload"
app="$dir/Payload/WordFlow.app"
ditto "$dir/Build/Products/Release-iphoneos/WordFlow.app" "$app"
widget="$app/PlugIns/Cards.appex"
test -x "$app/WordFlow"
test -x "$widget/Cards"
test "$(plutil -extract NSExtension.NSExtensionPointIdentifier raw "$widget/Info.plist")" = com.apple.widgetkit-extension
if [[ "$variant" == Group ]]; then
  # Preserve requested entitlements for the re-signer. No developer identity.
  for bundle in "$widget" "$app"; do
    codesign --force --sign - --timestamp=none --entitlements Probe.entitlements "$bundle"
    codesign -d --entitlements :- "$bundle" | grep -q group.dev.eserm.wordflow
  done
fi
out="$PWD/WordFlow-$variant.ipa"
(cd "$dir" && /usr/bin/zip -qry "$out" Payload)
unzip -tq "$out"
