#!/bin/bash
set -eu
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
# Only disposable signing material and synthetic records on a GitHub-hosted runner.
image="system-images;android-35;google_apis;x86_64"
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
"$ANDROID_HOME/emulator/emulator" -avd mmj -no-window -no-snapshot -no-audio -no-boot-anim -gpu swiftshader > "$RUNNER_TEMP/emu.log" 2>&1 &
pid=$!
trap 'kill "$pid" || true' EXIT
bt="$ANDROID_HOME/build-tools/35.0.0"
lib="$ANDROID_HOME/platforms/android-35/android.jar"
out="$RUNNER_TEMP/check"
mkdir -p "$out/classes"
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
adb install demo.apk
start(){ adb shell am start -W -n cn.mimaji.personal/.Main; }
view(){
 for i in {1..8};do
  if ! timeout 14 adb shell uiautomator dump /sdcard/ui.xml >/dev/null; then sleep 2;continue;fi
  adb exec-out cat /sdcard/ui.xml > ui.xml || continue
  if grep -q "$1" ui.xml;then echo "Found $1";return 0;fi
  sleep 2
 done
 adb logcat -d -s AndroidRuntime:E chromium:E | tail -35
 adb shell dumpsys window | grep -i mCurrentFocus || true
 head -c 2600 ui.xml || true
 return 1
}
tap(){
 python3 - "$1" <<'PY'
import sys,subprocess,re,xml.etree.ElementTree as ET
for n in ET.parse('ui.xml').iter('node'):
 a=n.attrib
 if sys.argv[1] in (a.get('text','')+' '+a.get('content-desc','')+' '+a.get('class','')):
  x,y,u,v=map(int,re.findall(r'[0-9]+',a['bounds']))
  subprocess.check_call(['adb','shell','input','tap',str((x+u)//2),str((y+v)//2)])
  break
else: raise Exception('missing '+sys.argv[1])
PY
}
start
sleep 6
view 'EditText'
tap EditText
adb shell input text 'audit.invalid'
adb shell input keyevent 66
view '浏览演示库'
adb shell am force-stop cn.mimaji.personal
start
view '浏览演示库'
tap '浏览演示库'
view 'Apple'
tap Apple
view '编辑'
echo ANDROID_OK
