#!/bin/bash
# Build an isolated simulator app. It contains only a synthetic, offline vault.
set -eu
target="$(xcrun simctl list devices available -j | python3 -c 'import json,sys;print(next(d["udid"] for ver,devices in json.load(sys.stdin)["devices"].items() if "iOS" in ver for d in devices if d["name"].startswith("iPhone")))' )"

app="$RUNNER_TEMP/Mimaji.app"
mkdir -p "$app"
cp Info.plist "$app/"
plutil -replace CFBundleSupportedPlatforms.0 -string iPhoneSimulator "$app/Info.plist"
plutil -replace CFBundleIdentifier -string cn.mimaji.audit "$app/Info.plist"
cp ../Android/native/src/main/assets/marks.json sample.json "$app/"
python3 - <<'PY'
from pathlib import Path
s=Path("Mimaji.swift").read_text().replace("else if p == .active","else if false && p == .active")
start=s.index("   .task{if !store.host.isEmpty")
end=s.index("\n",start)
Path("Audit.swift").write_text(s[:start]+'''
   .task{
    let shot=ProcessInfo.processInfo.environment["SHOT"] ?? ""
    if shot=="gate"{UserDefaults.standard.set(shot,forKey:"ready");return}
    let sealed=try! JSONDecoder().decode(Box.self,from:Data(contentsOf:Bundle.main.url(forResource:"sample",withExtension:"json")!))
    store.snapshot=Snapshot(host:"https://example.invalid",tag:"demo",box:sealed,date:Date())
    if shot=="unlock"{store.host="https://nas.example.com";store.online=true;UserDefaults.standard.set(shot,forKey:"ready");return}
    try! await store.unlock("example-only")
    let row=store.entries.first!
    precondition(row.identity=="sample" && row.str("pass")=="test-only")
    if shot=="0"{
    let k=try! sealed.derive("example-only")
    let result=try! sealed.encrypt(store.data!,k)
    let check=try! result.decrypt(k)
    precondition((check["rows"] as! [Row]).count==1)
    }
    var list=[Row]()
    for (i,title) in ["Apple","微信","GitHub","Google","支付宝","阿里云","Docker","Microsoft"].enumerated(){
     let r:Row=["uid":String(i),"user":"hello@example.com","platform":title,"group":i%2==0 ? "个人":"工作","pass":"example","fav":i==0,"totp":i<3 ? "JBSWY3DPEHPK3PXP":""]
     list.append(r)
    }
    store.data=["rows":list];store.online=true
    store.host="https://nas.example.com"
    UserDefaults.standard.set(shot,forKey:"ready")
    UserDefaults.standard.set("SIM_OK",forKey:"audit")
   }'''+s[end:])
s=Path("Native.swift").read_text()
s=s.replace("try await v.load(silent:true)","return")
s=s.replace('var tab=0','var tab=Int(ProcessInfo.processInfo.environment["SHOT"] ?? "0") ?? 0')
s=s.replace('var path=[String]()','var path=ProcessInfo.processInfo.environment["SHOT"]=="detail" ? ["0"]:[]')
s=s.replace('var draft:Draft?', 'var draft:Draft? = ProcessInfo.processInfo.environment["SHOT"]=="edit" ? Draft(row:["uid":"0","platform":"Apple","pass":"sample","user":"hello@example.com"],tag:"demo"):nil')
Path("Preview.swift").write_text(s)
PY
xcrun --sdk iphonesimulator swiftc -swift-version 5 -parse-as-library -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target "$(uname -m)-apple-ios16.0-simulator" Vault.swift OTP.swift Preview.swift Audit.swift -o "$app/Mimaji"
xcrun simctl boot "$target" || true
codesign --force --sign - "$app"
xcrun simctl bootstatus "$target" -b
xcrun simctl install "$target" "$app"
export SIMCTL_CHILD_SHOT=0
xcrun simctl launch "$target" cn.mimaji.audit -AppleLanguages "(zh-Hans)"
data=$(xcrun simctl get_app_container "$target" cn.mimaji.audit data)
for n in {1..50}; do
 if plutil -p "$data/Library/Preferences/cn.mimaji.audit.plist" 2>/dev/null | grep -q SIM_OK; then
  echo SIM_OK
  mkdir -p "$RUNNER_TEMP/shots"
  for shot in 0 1 unlock gate detail edit 2 3; do
    if [ "$shot" != 0 ]; then
     export SIMCTL_CHILD_SHOT=$shot
     xcrun simctl launch --terminate-running-process "$target" cn.mimaji.audit -AppleLanguages "(zh-Hans)"
    fi
    for wait in {1..55}; do
     if [ "$(plutil -extract ready raw -o - "$data/Library/Preferences/cn.mimaji.audit.plist" 2>/dev/null || true)" = "$shot" ];then break; fi
     sleep 1
    done
    sleep 7
    xcrun simctl io "$target" screenshot "$RUNNER_TEMP/shots/$shot.png"
    if [ "$shot" == 1 ];then sleep 7; xcrun simctl io "$target" screenshot "$RUNNER_TEMP/shots/otp.png";fi
  done
  exit 0
 fi
 sleep 1
done
plutil -p "$data/Library/Preferences/cn.mimaji.audit.plist" || true
xcrun simctl io "$target" screenshot "$RUNNER_TEMP/screen.png"
exit 1






