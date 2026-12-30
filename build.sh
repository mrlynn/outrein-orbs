#!/bin/zsh
# Turns the Swift files in "Sources" into a double-clickable app: Outrein Orbs.app
# You only need this after changing a Swift file. Changes to panel.html need no build.
set -e
cd "$(dirname "$0")"

echo "1 of 3  Building..."
rm -rf .build-app && mkdir -p ".build-app/Outrein Orbs.app/Contents/"{MacOS,Resources}
APP=".build-app/Outrein Orbs.app"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos26.0" Sources/*.swift -o "$APP/Contents/MacOS/Outrein Orbs"
cp Info.plist "$APP/Contents/Info.plist"
# Spare copies of the look, used only if panel.html or art is ever missing.
cp panel.html "$APP/Contents/Resources/"
cp -R art "$APP/Contents/Resources/art"
cp art/Orbs.icns "$APP/Contents/Resources/"

echo "2 of 3  Signing..."
# A steady signature lets macOS remember your microphone answer between builds.
# With no developer certificate on the Mac, "-" gives a basic local signature.
ID=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
./engine.sh "$APP" - || echo "       so this copy of Orbs needs the Outrein app."
codesign --force --sign "${ID:--}" "$APP" 2>/dev/null || codesign --force --sign - "$APP"

echo "3 of 3  Replacing the old app..."
# "Orbs" was the name before 0.1.0.
pkill -x "Outrein Orbs|Orbs" 2>/dev/null && sleep 0.5 || true
rm -rf Orbs.app "Outrein Orbs.app" && mv "$APP" "Outrein Orbs.app" && rm -rf .build-app
if [ "$1" = "--no-open" ]; then echo "Done. Double-click Outrein Orbs.app to start it."; exit; fi
open "Outrein Orbs.app"
echo "Done. Look at the bottom right corner of your screen."
