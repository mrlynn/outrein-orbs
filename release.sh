#!/bin/zsh
# Makes the installer that other people download: dist/Outrein-Orbs.dmg
# It never publishes anything. The last lines say what to do next.
#
# Apple must check ("notarize") an app before other Macs open it without a warning.
# Do this once, and paste an app-specific password from account.apple.com when it asks:
#   xcrun notarytool store-credentials orbs-notary --team-id YZ36Z8GSEN --apple-id <your Apple ID>
set -e
cd "$(dirname "$0")"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
PROFILE=${NOTARY_PROFILE:-orbs-notary}
ID=$(security find-identity -v -p codesigning | awk '/Developer ID Application/ {print $2; exit}')
[ -n "$ID" ] || { echo "There is no Developer ID Application certificate on this Mac."; exit 1; }

echo "1 of 4  Building Outrein Orbs $VERSION..."
rm -rf dist && mkdir -p "dist/disk/Outrein Orbs.app/Contents/"{MacOS,Resources}
APP="dist/disk/Outrein Orbs.app"
swiftc -O -swift-version 5 -target arm64-apple-macos26.0 Sources/*.swift -o "$APP/Contents/MacOS/Outrein Orbs"
cp Info.plist "$APP/Contents/Info.plist"
cp panel.html LICENSE NOTICE.md art/Orbs.icns "$APP/Contents/Resources/"
cp -R art "$APP/Contents/Resources/art"
xattr -cr "$APP"

echo "2 of 4  Signing..."
./engine.sh "$APP" "$ID"
codesign --force --options runtime --timestamp --entitlements Orbs.entitlements --sign "$ID" "$APP"
codesign --verify --deep --strict "$APP"

echo "3 of 4  Packing..."
ln -s /Applications dist/disk/Applications
hdiutil create -quiet -volname "Outrein Orbs" -srcfolder dist/disk -format UDZO -ov dist/Outrein-Orbs.dmg
codesign --force --timestamp --sign "$ID" dist/Outrein-Orbs.dmg
rm -rf dist/disk

echo "4 of 4  Asking Apple to check it..."
if xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1; then
  xcrun notarytool submit dist/Outrein-Orbs.dmg --keychain-profile "$PROFILE" --wait
  xcrun stapler staple dist/Outrein-Orbs.dmg
  spctl --assess --type open --context context:primary-signature dist/Outrein-Orbs.dmg
  (cd dist && shasum -a 256 Outrein-Orbs.dmg > SHA256SUMS.txt)
  echo "Done: dist/Outrein-Orbs.dmg is ready for other people."
  echo "To make a draft release from it: gh release create v$VERSION dist/Outrein-Orbs.dmg dist/SHA256SUMS.txt --draft --title \"Outrein Orbs $VERSION\" --notes-file release-notes.md"
else
  echo "Skipped: there is no saved Apple login called \"$PROFILE\". See the top of release.sh."
  echo "dist/Outrein-Orbs.dmg works on this Mac, but other Macs will warn about it."
fi
