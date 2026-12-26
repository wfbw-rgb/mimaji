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
# Test only a disposable copy, never inject sample data into release sources.
cp -R native "$RUNNER_TEMP/test-native"
cp -R res "$RUNNER_TEMP/res"
cd "$RUNNER_TEMP/test-native"
mkdir -p src/main/assets
cp "$GITHUB_WORKSPACE/iOS/sample.json" src/main/assets/
python3 - <<'PY'
from pathlib import Path
p=Path('src/main/java/Main.kt')
s=p.read_text().replace('  setContent{','''  box=JSONObject(assets.open("sample.json").bufferedReader().use{it.readText()})
  unlock("example-only")
  setContent{''').replace('key=k;db=data;', '''check(data.rows().first().text("pass")=="test-only")
  android.util.Log.i("MMJ","DECRYPT_OK")
  key=k;db=data;''')
p.write_text(s)
PY
gradle assembleDebug --max-workers=3
adb wait-for-device
for i in {1..60}; do
 if adb shell getprop sys.boot_completed | grep -q 1; then break;fi
 sleep 2
done
adb shell input keyevent 82
adb install --no-incremental build/outputs/apk/debug/*.apk
adb shell am start -W -n cn.mimaji.personal/.Main
sleep 10
timeout 10 adb logcat -d -s MMJ:I AndroidRuntime:E | tee result.log
grep -q DECRYPT_OK result.log
adb shell uiautomator dump /sdcard/ui.xml
adb exec-out cat /sdcard/ui.xml | grep -q Example
echo COMPOSE_OK
