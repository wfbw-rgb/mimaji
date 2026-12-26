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
python3 prepare.py "$app/Web"
python3 - <<'PY'
from pathlib import Path
s=Path("Mimaji.swift").read_text()
start=s.index("   .task{if !store.host.isEmpty")
end=s.index("\n",start)
Path("Audit.swift").write_text(s[:start]+'''
   .task{
    let box=Box(format:"mimaji-1",salt:Data(repeating:1,count:16),iv:Data(),ct:Data())
    let sample:Row=["rows":[["uid":"sample","platform":"Example","user":"demo","pass":"sample-password"]]]
    let k=try! box.derive("example-only")
    let sealed=try! box.encrypt(sample,k)
    store.snapshot=Snapshot(host:"https://example.invalid",tag:"demo",box:sealed,date:Date())
    try! await store.unlock("example-only")
   }'''+s[end:])
PY
cat >> "$app/Web/mobile.js" <<'JS'
(async()=>{
 try{
 for(let i=0;i<60&&!db;i++)await new Promise(r=>setTimeout(r,200));
 if(db?.rows[0]?.uid!=='sample'||!document.querySelector('.record'))throw Error('No records');
 if(await otp('JBSWY3DPEHPK3PXP').then(x=>x.length)!==6)throw Error('OTP');
 go('generator');if(!document.querySelector('#generated'))throw Error('Generator');
 go('me');if(!document.querySelector('.profilehero'))throw Error('Profile');
 go('all');await native('log',{list:[{type:'SIM_OK'}]});
 }catch(e){await native('log',{list:[{type:'SIM_FAIL',detail:String(e)}]})}
})();
JS
xcrun --sdk iphonesimulator swiftc -swift-version 5 -parse-as-library -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target "$(uname -m)-apple-ios16.0-simulator" Vault.swift OTP.swift LibraryWeb.swift Audit.swift -o "$app/Mimaji"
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
