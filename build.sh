#!/bin/zsh
# Compila Prisma y arma Prisma.app
set -e
cd "$(dirname "$0")"
APP="Prisma.app"
rm -rf "$APP" build
mkdir -p build "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target arm64-apple-macos13 Sources/main.swift -o build/Prisma-arm64 \
  -framework Cocoa -framework SpriteKit -framework AVFoundation
swiftc -O -swift-version 5 -target x86_64-apple-macos13 Sources/main.swift -o build/Prisma-x86_64 \
  -framework Cocoa -framework SpriteKit -framework AVFoundation
lipo -create build/Prisma-arm64 build/Prisma-x86_64 -output "$APP/Contents/MacOS/Prisma"

# Ícono
swiftc -O Sources/icon.swift -o build/makeicon -framework Cocoa
./build/makeicon build/icon1024.png
ICONSET=build/Prisma.iconset
mkdir -p $ICONSET
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon1024.png --out $ICONSET/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) build/icon1024.png --out $ICONSET/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns $ICONSET -o "$APP/Contents/Resources/Prisma.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Prisma</string>
  <key>CFBundleDisplayName</key><string>Prisma</string>
  <key>CFBundleIdentifier</key><string>com.benichi.prisma</string>
  <key>CFBundleExecutable</key><string>Prisma</string>
  <key>CFBundleIconFile</key><string>Prisma</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.arcade-games</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF

codesign --force --deep -s - "$APP"
echo "Listo: $(pwd)/$APP"
