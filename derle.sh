#!/bin/zsh
# MacOS Çentik'i build/ içinde derler. "./derle.sh --kur" ayrıca /Applications'a kurar.
set -e
cd "$(dirname "$0")"
APP="build/MacOS Çentik.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -parse-as-library -target arm64-apple-macos14 -o "$APP/Contents/MacOS/MacOSCentik" *.swift
cp logo/Centik.icns "$APP/Contents/Resources/Centik.icns"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>MacOS Çentik</string>
  <key>CFBundleIdentifier</key><string>com.akyworks.macoscentik</string>
  <key>CFBundleExecutable</key><string>MacOSCentik</string>
  <key>CFBundleDevelopmentRegion</key><string>tr</string>
  <key>CFBundleIconFile</key><string>Centik</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSCameraUsageDescription</key><string>Kamera aynasında kendini görebilmen için. Görüntü kaydedilmez.</string>
  <key>NSAppleEventsUsageDescription</key><string>Çalan şarkıyı göstermek, müziği yönetmek ve koyu görünüme geçmek için.</string>
</dict></plist>
PL
# Sertifika varsa onunla imzalanır: yoksa her derlemede müzik izni yeniden sorulur.
KIMLIK=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
codesign --force --sign "${KIMLIK:--}" "$APP"
echo "Derlendi: $APP"
if [[ "$1" == "--kur" ]]; then ditto "$APP" "/Applications/MacOS Çentik.app"; echo "Kuruldu: /Applications/MacOS Çentik.app"; fi
