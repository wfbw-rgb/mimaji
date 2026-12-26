#!/bin/bash
set -eu
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
# Only disposable signing material and synthetic records on a GitHub-hosted runner.
image="system-images;android-34;default;x86_64"
sdkmanager --install "$image" 'platforms;android-35' 'build-tools;35.0.0' emulator >/dev/null
export ANDROID_AVD_HOME="$RUNNER_TEMP/avds"
mkdir -p "$ANDROID_AVD_HOME"
echo no | avdmanager create avd -d pixel_5 -n mmj -k "$image" --force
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
mkdir -p "$RUNNER_TEMP/shots" src/main/assets
cp "$GITHUB_WORKSPACE/iOS/sample.json" src/main/assets/
python3 - <<'PY'
from pathlib import Path
p=Path('src/main/java/Main.kt')
s=p.read_text().replace('  setContent{','''  box=JSONObject(assets.open("sample.json").bufferedReader().use{it.readText()})
  host="https://nas.example.com";readOnly=false;quick=false
  when(intent.getStringExtra("shot")){
    "gate"->{host="";box=null}
    "unlock"->{}
    else->unlock("example-only")
  }
  setContent{''').replace('key=k;db=data;', '''check(data.rows().first().text("pass")=="test-only")
  android.util.Log.i("MMJ","DECRYPT_OK")
  val arr=JSONArray()
  listOf("Apple","微信","GitHub","Google","支付宝","阿里云","Docker","Microsoft").forEachIndexed{i,t->
   arr.put(fresh().put("platform",t).put("user","hello@example.com").put("group",if(i%2==0)"个人" else "工作").put("pass","test-only").put("fav",i==0).put("totp",if(i<3)"JBSWY3DPEHPK3PXP" else ""))
  }
  data.put("rows",arr)
  if(intent.getStringExtra("shot")=="detail")selected=arr.getJSONObject(0).text("uid")
  if(intent.getStringExtra("shot")=="edit")editing=arr.getJSONObject(0)
  key=k;db=data;''')
# Only the isolated sample build permits screenshots.
s=s.replace('else if(!busy&&!readOnly&&editing==null)runJob{sync()}','').replace('window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)','').replace('var tab by remember{mutableIntStateOf(0)}','var tab by remember{mutableIntStateOf(intent.getStringExtra("shot")?.toIntOrNull()?:0)}')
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
for i in 0 1 2 3 detail edit gate unlock;do
 adb shell am force-stop cn.mimaji.personal
 adb logcat -c
 adb shell am start -W -n cn.mimaji.personal/.Main --es shot "$i"
 if [[ "$i" != gate && "$i" != unlock ]];then
  for delay in {1..30};do
    if timeout 5 adb logcat -d -s MMJ:I | grep -q DECRYPT_OK; then break;fi
    sleep 1
  done
 fi
 sleep 4
 adb exec-out screencap -p > "$RUNNER_TEMP/shots/$i.png"
 if [ "$i" == 0 ];then
  timeout 10 adb logcat -d -s MMJ:I AndroidRuntime:E | tee result.log
  grep -q DECRYPT_OK result.log
  adb shell uiautomator dump /sdcard/ui.xml
  adb exec-out cat /sdcard/ui.xml | grep -q Apple
 fi
done
echo COMPOSE_OK


