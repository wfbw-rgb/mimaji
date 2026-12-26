package cn.mimaji.personal;
import android.content.*;
import android.hardware.biometrics.*;
import android.os.*;
import android.security.keystore.*;
import android.util.AtomicFile;
import android.util.Base64;
import android.webkit.JavascriptInterface;
import java.io.*;
import java.security.KeyStore;
import javax.crypto.*;
import javax.crypto.spec.GCMParameterSpec;
import org.json.JSONObject;

// Only packaged documents run in this WebView. Authentication is bound to the cipher operation.
final class Device {
 private final Main main;
 private final String origin;
 private final SharedPreferences prefs;
 private final AtomicFile file;
 private static final String ALIAS="mimaji.quick.1";
 private CancellationSignal pending;
 Device(Main activity,String server){
  main=activity;origin=server;
  prefs=main.getSharedPreferences("quick",0);
  file=new AtomicFile(new File(main.getNoBackupFilesDir(),"offline.json"));
 }
 private KeyStore keys()throws Exception{
  KeyStore keys=KeyStore.getInstance("AndroidKeyStore");keys.load(null);return keys;
 }
 private String encode(byte[] bytes){return Base64.encodeToString(bytes,Base64.NO_WRAP);}
 private byte[] decode(String field){return Base64.decode(prefs.getString(field,""),Base64.NO_WRAP);}
 @JavascriptInterface public boolean enabled(){return origin.equals(prefs.getString("host",""));}
 @JavascriptInterface public void forget(){
  prefs.edit().clear().commit();
  try{keys().deleteEntry(ALIAS);}catch(Exception ignored){}
 }
 static final Object guard=new Object();
 @JavascriptInterface public void clearCache(){synchronized(guard){file.delete();}}
 @JavascriptInterface public String read(){
  synchronized(guard){
   try{
    JSONObject cached=new JSONObject(new String(file.readFully(),"UTF-8"));
    if(origin.equals(cached.getString("origin"))) return cached.toString();
   }catch(Exception ignored){}
   return "";
  }
 }
 @JavascriptInterface public boolean cache(String json){
  synchronized(guard){
   FileOutputStream out=null;
   try{
    JSONObject box=new JSONObject(json);
    if(!"mimaji-1".equals(box.getString("format"))||!box.has("ct"))return false;
    JSONObject snap=new JSONObject().put("origin",origin).put("time",System.currentTimeMillis()).put("box",box);
    out=file.startWrite();
    out.write(snap.toString().getBytes("UTF-8"));file.finishWrite(out);return true;
   }catch(Exception e){if(out!=null)file.failWrite(out);return false;}
  }
 }
 void stop(){if(pending!=null)pending.cancel();pending=null;}
 @JavascriptInterface public void verify(String secret,String id){
  main.runOnUiThread(()->begin(secret,id));
 }
 private void report(String id,String value){
  main.js("verified("+JSONObject.quote(id)+","+JSONObject.quote(value)+")");
 }
 private void begin(String secret,String id){
  boolean setup=!secret.isEmpty();
  stop();
  try{
   Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
   if(setup){
    forget();
    KeyGenerator gen=KeyGenerator.getInstance("AES","AndroidKeyStore");
    gen.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
     .setBlockModes("GCM").setEncryptionPaddings("NoPadding").setKeySize(256)
     .setUserAuthenticationRequired(true).setInvalidatedByBiometricEnrollment(true).build());
    cipher.init(Cipher.ENCRYPT_MODE,gen.generateKey());
   }else{
    if(!enabled())throw new Exception();
    cipher.init(Cipher.DECRYPT_MODE,keys().getKey(ALIAS,null),new GCMParameterSpec(128,decode("iv")));
   }
   CancellationSignal signal=new CancellationSignal();pending=signal;
   BiometricPrompt.Builder builder=new BiometricPrompt.Builder(main).setTitle(setup?"启用生物识别":"解锁密码集")
    .setSubtitle(origin).setNegativeButton("取消",main.getMainExecutor(),(d,i)->report(id,""));
   if(Build.VERSION.SDK_INT>=30)builder.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG);
   builder.build().authenticate(new BiometricPrompt.CryptoObject(cipher),signal,main.getMainExecutor(),new BiometricPrompt.AuthenticationCallback(){
    @Override public void onAuthenticationError(int err,CharSequence msg){report(id,"");}
    @Override public void onAuthenticationSucceeded(BiometricPrompt.AuthenticationResult result){
     if(signal!=pending||main.isDestroyed())return;
     pending=null;
     try{
      Cipher c=result.getCryptoObject().getCipher();
      c.updateAAD(origin.getBytes("UTF-8"));
      if(setup){
       byte[] bytes=c.doFinal(Base64.decode(secret,Base64.NO_WRAP));
       boolean ok=prefs.edit().putString("host",origin).putString("iv",encode(c.getIV())).putString("sealed",encode(bytes)).commit();
       report(id,ok?"ok":"");
      }else report(id,encode(c.doFinal(decode("sealed"))));
     }catch(Exception e){forget();report(id,"");}
    }
   });
  }catch(Exception e){forget();report(id,"");}
 }
}
