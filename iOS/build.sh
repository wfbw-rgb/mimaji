set -euo pipefail
app=Payload/Mimaji.app
mkdir -p "$app"
cp Info.plist "$app/"
python3 prepare.py "$app/Web"
icons=Resources.xcassets/AppIcon.appiconset
mkdir -p "$icons"
swift Icon.swift "$icons"
echo '{"info":{"author":"xcode","version":1},"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}]}' > "$icons/Contents.json"
xcrun actool Resources.xcassets --compile "$app" --platform iphoneos --minimum-deployment-target 16.0 --app-icon AppIcon --target-device iphone --target-device ipad --output-partial-info-plist icons.plist
/usr/libexec/PlistBuddy -c "Merge icons.plist" "$app/Info.plist"
test -s "$app/Assets.car"
plutil -extract CFBundleIcons xml1 -o - "$app/Info.plist"
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -O -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios16.0 Vault.swift OTP.swift LibraryWeb.swift Mimaji.swift -o "$app/Mimaji"
zip -qr Mimaji-iOS-1.0.4-unsigned.ipa Payload
