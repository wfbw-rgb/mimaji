param([string]$Sdk=$env:ANDROID_HOME,[string]$Jdk=$env:JAVA_HOME)
$ErrorActionPreference='Stop'
$env:JAVA_HOME=$Jdk
$bt=Join-Path $Sdk 'build-tools\35.0.0'
$jar=Join-Path $Sdk 'platforms\android-35\android.jar'
$keys=Join-Path $env:LOCALAPPDATA 'MimajiAndroidSigning'
$keystore=Join-Path $keys 'personal.p12'
$secret=Join-Path $keys 'password.dpapi'
function Invoke-BuildStep($exe){
 & $exe @args
 if($LASTEXITCODE -ne 0){throw "$exe failed"}
}
Push-Location $PSScriptRoot
try{
 $tmp=Join-Path ([IO.Path]::GetTempPath()) ('mmj-'+[guid]::NewGuid())
 New-Item -ItemType Directory -Path "$tmp\classes","$tmp\dex" | Out-Null
 Invoke-BuildStep "$bt\aapt.exe" package -f -M AndroidManifest.xml -S res -A assets -I $jar -F "$tmp\base.apk"
 Invoke-BuildStep "$Jdk\bin\javac.exe" -encoding UTF-8 -source 8 -target 8 -bootclasspath "$jar;$bt\core-lambda-stubs.jar" -d "$tmp\classes" Main.java Device.java FillService.java FillActivity.java
 Invoke-BuildStep "$Jdk\bin\jar.exe" cf "$tmp\code.jar" -C "$tmp\classes" .
 Invoke-BuildStep "$bt\d8.bat" --min-api 29 --lib $jar --output "$tmp\dex" "$tmp\code.jar"
 Push-Location "$tmp\dex"
 try{Invoke-BuildStep "$bt\aapt.exe" add "$tmp\base.apk" classes.dex}finally{Pop-Location}
 Invoke-BuildStep "$bt\zipalign.exe" -f -p 4 "$tmp\base.apk" "$tmp\aligned.apk"
 if(!(Test-Path $secret) -and !(Test-Path $keystore)){
  New-Item -ItemType Directory -Path $keys -Force | Out-Null
  $random=New-Object byte[] 32
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($random)
  ConvertTo-SecureString ([Convert]::ToBase64String($random)) -AsPlainText -Force | ConvertFrom-SecureString | Set-Content $secret
 }
 $env:MMJ_SIGN=[Net.NetworkCredential]::new('',(Get-Content $secret | ConvertTo-SecureString)).Password
 if(!(Test-Path $keystore)){
  Invoke-BuildStep "$Jdk\bin\keytool.exe" -genkeypair -keystore $keystore '-storepass:env' MMJ_SIGN -alias mimaji -keyalg RSA -keysize 3072 -validity 10950 -dname 'CN=Mimaji Personal'
 }
 Invoke-BuildStep "$bt\apksigner.bat" sign --ks $keystore --ks-pass env:MMJ_SIGN --out ..\Mimaji-1.0.4.apk "$tmp\aligned.apk"
}finally{
 Remove-Item Env:MMJ_SIGN -ErrorAction SilentlyContinue
 Pop-Location
}
