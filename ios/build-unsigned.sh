#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v xcodebuild >/dev/null; then
  echo 'Se requiere macOS con Xcode. Este script no compila en Linux ni en el iPad.' >&2
  exit 1
fi
xcodebuild -project PrismaMix.xcodeproj -scheme PrismaMix -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
mkdir -p build/ipa/Payload
cp -R build/Build/Products/Release-iphoneos/PrismaMix.app build/ipa/Payload/
(cd build/ipa && /usr/bin/zip -qr ../PRISMA-MIX-unsigned.ipa Payload)
echo 'Generada build/PRISMA-MIX-unsigned.ipa. Sin firma: NO se instala directamente. Requiere firma y aprovisionamiento válidos.'
