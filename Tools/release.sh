#!/bin/zsh
# Yukimachi をサイトで配るためのファイル（dist/Yukimachi.dmg）を作る。
#
# やること:
#   1. 配布用（Release）でビルドして、Developer ID で署名する
#   2. ドラッグでインストールできる DMG を作って署名する
#   3. Apple に公証（ノータリゼーション）してもらい、結果を DMG に貼りつける
#   4. macOS がちゃんと開けると判定するか確かめる
#
# 使う前に一度だけ必要なこと（README_配布.md を参照）:
#   - Apple Developer Program に入り、Xcode で「Developer ID Application」証明書を作る
#   - 公証用の資格情報をキーチェーンに保存する:
#       xcrun notarytool store-credentials yukimachi-notary --apple-id <Apple ID> --team-id <チームID>
#
# 使い方:
#   TEAM_ID=XXXXXXXXXX ./Tools/release.sh

set -euo pipefail

TEAM_ID="${TEAM_ID:?TEAM_ID（10文字のチームID）を指定してください。例: TEAM_ID=ABCDE12345 ./Tools/release.sh}"
NOTARY_PROFILE="${NOTARY_PROFILE:-yukimachi-notary}"

cd "$(dirname "$0")/.."
OUT="dist"
rm -rf "$OUT"
mkdir -p "$OUT"

echo "==> 1/4 配布用にビルドして署名"
xcodebuild -project Yukimachi.xcodeproj -scheme Yukimachi -configuration Release \
  -archivePath "$OUT/Yukimachi.xcarchive" archive \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Developer ID Application" \
  ENABLE_HARDENED_RUNTIME=YES \
  OTHER_CODE_SIGN_FLAGS="--timestamp" \
  | grep -E "error:|ARCHIVE" || true

cat > "$OUT/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Developer ID Application</string>
</dict>
</plist>
EOF

xcodebuild -exportArchive \
  -archivePath "$OUT/Yukimachi.xcarchive" \
  -exportPath "$OUT/export" \
  -exportOptionsPlist "$OUT/ExportOptions.plist" \
  | grep -E "error:|EXPORT" || true

APP="$OUT/export/Yukimachi.app"
[[ -d "$APP" ]] || { echo "アプリの書き出しに失敗しました"; exit 1; }
codesign --verify --deep --strict "$APP"

echo "==> 2/4 DMG を作って署名"
STAGE="$OUT/dmg"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"   # 開いたらアプリをここへドラッグ
hdiutil create -volname "Yukimachi" -srcfolder "$STAGE" -ov -format UDZO "$OUT/Yukimachi.dmg" >/dev/null
codesign --sign "Developer ID Application" --timestamp "$OUT/Yukimachi.dmg"

echo "==> 3/4 Apple に公証してもらう（数分かかります）"
xcrun notarytool submit "$OUT/Yukimachi.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$OUT/Yukimachi.dmg"

echo "==> 4/4 確認"
spctl --assess --type open --context context:primary-signature --verbose "$OUT/Yukimachi.dmg"

echo
echo "できました: $OUT/Yukimachi.dmg"
echo "このファイルをサイトに置けば、誰でもダウンロードして開けます。"
