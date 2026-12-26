#!/bin/bash
set -eu
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
# Only disposable signing material and synthetic records on a GitHub-hosted runner.
image="system-images;android-34;default;x86_64"
sdkmanager --install "$image" 'platforms;android-35' 'build-tools;35.0.0' emulator >/dev/null
export ANDROID_AVD_HOME="$RUNNER_TEMP/avds"
mkdir -p "$ANDROID_AVD_HOME"
echo no | avdmanager create avd -n mmj -k "$image" --force
if [ ! -f "$ANDROID_AVD_HOME/mmj.ini" ];then
 file=$(find "$HOME" "$RUNNER_TEMP" -name mmj.ini -print -quit)
 test -n "$file"
 export ANDROID_AVD_HOME="$(dirname "$file")"
fi
sudo chown "$(id -un)" /dev/kvm
"$ANDROID_HOME/emulator/emulator" -avd mmj -no-window -no-snapshot -no-audio -no-boot-anim -gpu off -feature -Vulkan -no-metrics > "$RUNNER_TEMP/emu.log" 2>&1 &
pid=$!
trap 'kill "$pid" || true' EXIT
bt="$ANDROID_HOME/build-tools/35.0.0"
lib="$ANDROID_HOME/platforms/android-35/android.jar"
out="$RUNNER_TEMP/check"
mkdir -p "$out/classes"
# Exercise the bundled pages inside WebView without relying on accessibility timing.
# Only the disposable simulator APK receives the test hooks.
python3 - <<'PY'
from pathlib import Path
p=Path("Main.java")
s=p.read_text()
assert "public final class Export {" in s
p.write_text(s.replace("public final class Export {", """public final class Export {
        @JavascriptInterface public void report(String stage){android.util.Log.i("MMJ_AUDIT",stage);}
"""))
PY
cat >> assets/start.js <<'JS'

setTimeout(()=>{VaultExport.report('SETUP');input.value='audit.invalid';document.querySelector('#go').click()},500);
JS
cat >> assets/events.js <<'JS'

(async()=>{
 try{
  if(location.origin!=="https://audit.invalid")throw Error("origin");
  for(let i=0;i<100&&!document.querySelector('[data-a=demo]');i++)await new Promise(r=>setTimeout(r,250));
  document.querySelector('[data-a=demo]').click();
  await new Promise(r=>setTimeout(r,500));
  document.querySelector('.record').click();
  await new Promise(r=>setTimeout(r,500));
  if(!document.querySelector('[data-a=edit]')) throw Error('edit');
  VaultExport.report("DEMO_OK");
 }catch(e){VaultExport.report("ERR "+e.message)}
})();
JS
"$bt/aapt" package -f -M AndroidManifest.xml -S res -A assets -I "$lib" -F "$out/raw.apk"
javac -encoding UTF-8 -source 8 -target 8 -bootclasspath "$lib:$bt/core-lambda-stubs.jar" -d "$out/classes" *.java
cd "$out"
jar cf code.jar -C classes .
"$bt/d8" --min-api 29 --lib "$lib" code.jar
"$bt/aapt" add raw.apk classes.dex
"$bt/zipalign" -f 4 raw.apk aligned.apk
keytool -genkeypair -keystore demo.p12 -storepass emulator -alias demo -keyalg RSA -validity 1 -dname CN=Emulator
"$bt/apksigner" sign --ks demo.p12 --ks-pass pass:emulator --out demo.apk aligned.apk
for n in {1..75}; do
 if adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; then break; fi
 if ! kill -0 "$pid"; then tail -30 "$RUNNER_TEMP/emu.log";exit 1;fi
 sleep 2
done
adb shell input keyevent 82
adb shell wm dismiss-keyguard
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb install --no-incremental demo.apk
start(){ adb shell am start -W -n cn.mimaji.personal/.Main; }
check(){
 adb logcat -c
 start
 adb logcat -s MMJ_AUDIT:I AndroidRuntime:E chromium:I > "$out/session.log" &
 local reader=$!
 for i in {1..55};do
  if ! kill -0 "$pid";then tail -25 "$out/session.log"; exit 1;fi
  if grep -q DEMO_OK session.log; then kill "$reader" || true; echo DEMO_OK;return 0;fi
  sleep 2
 done
 timeout 10 adb logcat -d -s MMJ_AUDIT:I AndroidRuntime:E chromium:I | tail -35
 adb shell dumpsys window | grep -i mCurrentFocus || true
 return 1
}
check
adb logcat -d -s MMJ_AUDIT:I | grep -q SETUP
adb shell am force-stop cn.mimaji.personal
check
if adb logcat -d -s MMJ_AUDIT:I | grep -q SETUP;then exit 1;fi
echo ANDROID_OK
