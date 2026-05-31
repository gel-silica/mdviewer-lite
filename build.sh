#!/usr/bin/env bash
# ============================================================
#  MDViewer Lite — build script
#  vendor JS 取得 -> template.html 合成 -> swiftc ビルド ->
#  .app 組立 -> アイコン生成 -> アドホック署名
# ============================================================
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="MDViewer Lite"
EXEC="MDViewerLite"
BUNDLE_ID="com.silicagel.mdviewer-lite"
VERSION="1.0"
MIN_OS="12.0"

APP="$APP_NAME.app"
RES="$APP/Contents/Resources"
MACOS="$APP/Contents/MacOS"
VEN="resources/vendor"
BUILD=".build"

echo "▸ クリーンアップ"
rm -rf "$APP" "$BUILD"
mkdir -p "$MACOS" "$RES" "$VEN" "$BUILD"

# ---- 1. vendor ライブラリ取得（キャッシュ） ----------------------------
fetch() { # url dest
  if [ ! -s "$2" ]; then
    echo "  ↓ $(basename "$2")"
    curl -fsSL "$1" -o "$2"
  fi
}
echo "▸ vendor ライブラリ"
fetch "https://cdn.jsdelivr.net/npm/marked@12.0.2/marked.min.js"                                  "$VEN/marked.min.js"
fetch "https://cdn.jsdelivr.net/npm/dompurify@3.1.6/dist/purify.min.js"                           "$VEN/purify.min.js"
fetch "https://cdn.jsdelivr.net/gh/highlightjs/cdn-release@11.9.0/build/highlight.min.js"         "$VEN/highlight.min.js"
fetch "https://cdn.jsdelivr.net/gh/highlightjs/cdn-release@11.9.0/build/styles/github.min.css"    "$VEN/github.min.css"
fetch "https://cdn.jsdelivr.net/gh/highlightjs/cdn-release@11.9.0/build/styles/github-dark.min.css" "$VEN/github-dark.min.css"

# ---- 2. template.html 合成 -------------------------------------------
echo "▸ template.html 合成"
TPL="$RES/template.html"
{
  cat <<'HEAD'
<!doctype html>
<html lang="ja">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title></title>
<style>
HEAD
  echo '@media (prefers-color-scheme: light){'; cat "$VEN/github.min.css";      echo '}'
  echo '@media (prefers-color-scheme: dark){';  cat "$VEN/github-dark.min.css"; echo '}'
  echo '</style>'
  echo '<style>'; cat resources/app.css; echo '</style>'
  cat <<'BODY'
</head>
<body>
<div class="toolbar"></div>
<main id="content" class="markdown-body" style="display:none"></main>
<div id="empty" class="empty">
<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"><path d="M5 4.5A1.5 1.5 0 0 1 6.5 3H14l5 5v11.5A1.5 1.5 0 0 1 17.5 21h-11A1.5 1.5 0 0 1 5 19.5z"/><path d="M14 3v5h5"/><path d="M8.5 13.5h7M8.5 16.5h4.5"/></svg>
<div class="empty-title">Markdown ファイルを開く</div>
<div class="empty-hint">ここにドラッグ＆ドロップ、または ⌘O で開く</div>
</div>
<script>
BODY
  cat "$VEN/marked.min.js";    echo ';</script><script>'
  cat "$VEN/highlight.min.js"; echo ';</script><script>'
  cat "$VEN/purify.min.js";    echo ';</script><script>'
  cat resources/viewer.js
  cat <<'TAIL'
</script>
</body>
</html>
TAIL
} > "$TPL"

# ---- 3. アイコン -----------------------------------------------------
# 生成済み .icns があれば再利用（WindowServer 不要）。無ければ描画して生成。
if [ -s resources/AppIcon.icns ]; then
  echo "▸ アイコン（キャッシュ）"
  cp resources/AppIcon.icns "$RES/AppIcon.icns"
else
  echo "▸ アイコン生成"
  swift tools/make_icon.swift "$BUILD/AppIcon.iconset" >/dev/null
  iconutil -c icns "$BUILD/AppIcon.iconset" -o "$RES/AppIcon.icns"
  cp "$RES/AppIcon.icns" resources/AppIcon.icns
fi

# ---- 4. Info.plist ---------------------------------------------------
echo "▸ Info.plist"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>$EXEC</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_OS</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeName</key><string>Markdown Document</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array><string>net.daringfireball.markdown</string><string>public.markdown</string></array>
      <key>CFBundleTypeExtensions</key>
      <array><string>md</string><string>markdown</string><string>mdown</string><string>mkd</string><string>mdtext</string><string>qmd</string><string>rmd</string></array>
    </dict>
    <dict>
      <key>CFBundleTypeName</key><string>Plain Text</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key><array><string>public.plain-text</string></array>
      <key>CFBundleTypeExtensions</key><array><string>txt</string><string>text</string></array>
    </dict>
  </array>
</dict>
</plist>
PLIST

printf 'APPL????' > "$APP/Contents/PkgInfo"

# ---- 5. Swift コンパイル --------------------------------------------
echo "▸ swiftc コンパイル"
ARCH="$(uname -m)"
swiftc -O -swift-version 5 -target "${ARCH}-apple-macos${MIN_OS}" \
  -framework Cocoa -framework WebKit -framework UniformTypeIdentifiers \
  src/main.swift src/AppDelegate.swift src/ViewerController.swift \
  -o "$MACOS/$EXEC"

# ---- 6. アドホック署名 ----------------------------------------------
echo "▸ アドホック署名"
codesign --force --sign - --timestamp=none "$APP" >/dev/null 2>&1 || \
  codesign --force --sign - "$APP"

SIZE="$(du -sh "$APP" | cut -f1)"
echo ""
echo "✓ 完成: $APP  ($SIZE)"
echo "  起動: open \"$APP\"    関連付け確認: 任意の .md を右クリック →「このアプリで開く」"
