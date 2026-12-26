set -euo pipefail
app=Payload/Mimaji.app
mkdir -p "$app"
cp Info.plist "$app/"
python3 prepare.py "$app/Web"
swift Icon.swift "$app"
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -O -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios16.0 Vault.swift OTP.swift LibraryWeb.swift Mimaji.swift -o "$app/Mimaji"
zip -qr Mimaji-iOS-1.0.2-unsigned.ipa Payload
