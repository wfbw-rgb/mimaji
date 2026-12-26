#!/bin/bash
# Build an isolated simulator app. It contains only a synthetic, offline vault.
set -eu
target="$(xcrun simctl list devices available -j | python3 -c 'import json,sys;print(next(d["udid"] for ver,devices in json.load(sys.stdin)["devices"].items() if "iOS" in ver for d in devices if d["name"].startswith("iPhone")))' )"
xcrun simctl boot "$target" || true
app="$RUNNER_TEMP/Mimaji.app"
mkdir -p "$app"
cp Info.plist "$app/"
plutil -replace CFBundleSupportedPlatforms.0 -string iPhoneSimulator "$app/Info.plist"
plutil -replace CFBundleIdentifier -string cn.mimaji.audit "$app/Info.plist"
cp sample.json "$app/"
python3 - <<'PY'
from pathlib import Path
s=Path("Mimaji.swift").read_text()
start=s.index("   .task{if !store.host.isEmpty")
end=s.index("\n",start)
Path("Audit.swift").write_text(s[:start]+'''
   .task{
    let sealed=try! JSONDecoder().decode(Box.self,from:Data(contentsOf:Bundle.main.url(forResource:"sample",withExtension:"json")!))
    store.snapshot=Snapshot(host:"https://example.invalid",tag:"demo",box:sealed,date:Date())
    try! await store.unlock("example-only")
    let row=store.entries.first!
    precondition(row.identity=="sample" && row.str("pass")=="test-only")
    let k=try! sealed.derive("example-only")
    let result=try! sealed.encrypt(store.data!,k)
    let check=try! result.decrypt(k)
    precondition((check["rows"] as! [Row]).count==1)
    UserDefaults.standard.set("SIM_OK",forKey:"audit")
   }'''+s[end:])
PY
xcrun --sdk iphonesimulator swiftc -swift-version 5 -parse-as-library -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target "$(uname -m)-apple-ios16.0-simulator" Vault.swift OTP.swift Native.swift Audit.swift -o "$app/Mimaji"
codesign --force --sign - "$app"
xcrun simctl bootstatus "$target" -b
xcrun simctl install "$target" "$app"
xcrun simctl launch "$target" cn.mimaji.audit
data=$(xcrun simctl get_app_container "$target" cn.mimaji.audit data)
for n in {1..50}; do
 if plutil -p "$data/Library/Preferences/cn.mimaji.audit.plist" 2>/dev/null | grep -q SIM_OK; then echo SIM_OK; exit 0; fi
 sleep 1
done
plutil -p "$data/Library/Preferences/cn.mimaji.audit.plist" || true
xcrun simctl io "$target" screenshot "$RUNNER_TEMP/screen.png"
exit 1
