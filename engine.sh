#!/bin/zsh
# engine.sh <app> <signature> : puts Outrein's engine inside Orbs, so Orbs also works without Outrein.
# It is copied from the Outrein in your Applications folder, which must be 0.8.1 or newer.
set -e
FROM=${ENGINE_FROM:-/Applications/Outrein.app} TO="$1/Contents/Helpers"
VERSION=$(defaults read "$FROM/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo 0)
autoload -U is-at-least
is-at-least 0.8.1 "$VERSION" || { echo "No engine: Outrein 0.8.1 or newer isn't in Applications."; exit 1; }
mkdir -p "$TO"
for part in outrein llama-server; do
  lipo -thin arm64 "$FROM/Contents/MacOS/$part" -output "$TO/$part"      # Orbs is only for Apple silicon
  if [ "$2" = "-" ]; then codesign --force --sign - "$TO/$part" 2>/dev/null
  else codesign --force --options runtime --timestamp --sign "$2" "$TO/$part" 2>/dev/null; fi
done
echo "       with the engine of Outrein $VERSION"
