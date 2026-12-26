set -euo pipefail
app=Payload/Mimaji.app
mkdir -p "$app"
cp Info.plist "$app/"
swift Icon.swift "$app"
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -O -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios16.0 Vault.swift OTP.swift Mimaji.swift -o "$app/Mimaji"
zip -qr Mimaji-iOS-1.0.0-unsigned.ipa Payload
