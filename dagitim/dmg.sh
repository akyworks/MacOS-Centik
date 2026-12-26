#!/bin/zsh
# Dağıtım dosyasını hazırlar: derler, Developer ID ile imzalar, DMG yapar, Apple onayından (notarization) geçirir.
#   dagitim/dmg.sh           imzalı DMG hazırlar
#   dagitim/dmg.sh --onay    ayrıca Apple'a gönderir ve onayı dosyaya ekler
# Gereken: anahtar zincirinde "Developer ID Application" sertifikası; onay için notarytool profili (NOTARY_PROFILE).
set -e
cd "$(dirname "$0")/.."
./derle.sh
APP="build/MacOS Çentik.app"; DMG="build/MacOS-Centik.dmg"; KIMLIK="${SIGN_ID:-Developer ID Application}"; PROFIL="${NOTARY_PROFILE:-AKY-noter}"
codesign --force --timestamp --options runtime --entitlements dagitim/yetkiler.entitlements --sign "$KIMLIK" "$APP"
codesign --verify --strict "$APP"
onay() {
  xcrun notarytool submit "$1" --keychain-profile "$PROFIL" --wait --timeout 30m | tee build/onay.txt
  grep -q "status: Accepted" build/onay.txt
}
if [[ "$1" == "--onay" ]]; then   # uygulamanın kendisi de onay taşısın: internetsiz ilk açılışta da uyarı çıkmaz
  ditto -c -k --keepParent "$APP" build/onay.zip
  onay build/onay.zip
  xcrun stapler staple "$APP"
fi
K=$(mktemp -d)
ditto "$APP" "$K/MacOS Çentik.app"; ln -s /Applications "$K/Applications"
hdiutil create -quiet -ov -fs HFS+ -format UDZO -volname "MacOS Çentik" -srcfolder "$K" "$DMG"
rm -rf "$K"
codesign --force --timestamp --sign "$KIMLIK" "$DMG"
if [[ "$1" == "--onay" ]]; then onay "$DMG"; xcrun stapler staple "$DMG"; fi
echo "Hazır: $DMG"
