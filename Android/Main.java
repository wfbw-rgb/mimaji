package cn.mimaji.personal;

import android.app.Activity;
import android.content.*;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.webkit.*;
import android.widget.Toast;
import java.io.*;
import java.net.URI;
import java.util.*;
import org.json.JSONObject;

public class Main extends Activity {
    private Device device;
    String recipient(){return "";}
    void fill(String user,String pass){}
    private WebView page;
    private SharedPreferences prefs;
    private String origin;
    private static final String SETUP="https://setup.invalid";
    private ValueCallback<Uri[]> picker;
    private String backup;
    private boolean switching;
    private final Handler timer=new Handler(Looper.getMainLooper());
    private final Runnable autoLock=()->js("backgroundLock()");

    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        getWindow().getDecorView().setSystemUiVisibility(8208);
        prefs=getSharedPreferences("profile",MODE_PRIVATE);
        origin=prefs.getString("origin",SETUP);
        page=new WebView(this);
        page.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        android.widget.FrameLayout frame=new android.widget.FrameLayout(this);
        frame.setBackgroundColor(0xffeff4fc);
        page.setBackgroundColor(0xffeff4fc);
        frame.addView(page);
        Window window=getWindow();
        window.setStatusBarColor(0xffeff4fc);
        window.setNavigationBarContrastEnforced(false);
        window.setNavigationBarColor(0xffeff4fc);
        if(Build.VERSION.SDK_INT>=30)window.setDecorFitsSystemWindows(false);
        frame.setOnApplyWindowInsetsListener((v,w)->{
            if(Build.VERSION.SDK_INT>=30){
                android.graphics.Insets in=w.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout()|WindowInsets.Type.ime());
                v.setPadding(in.left,in.top,in.right,in.bottom);
                return WindowInsets.CONSUMED;
            }
            v.setPadding(w.getSystemWindowInsetLeft(),w.getSystemWindowInsetTop(),w.getSystemWindowInsetRight(),w.getSystemWindowInsetBottom());
            return w.consumeSystemWindowInsets();
        });
        setContentView(frame);
        frame.requestApplyInsets();
        WebSettings s=page.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        s.setCacheMode(WebSettings.LOAD_NO_CACHE);
        CookieManager.getInstance().setAcceptThirdPartyCookies(page,false);
        page.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r){return true;}
            @Override public WebResourceResponse shouldInterceptRequest(WebView w,WebResourceRequest r){
                Uri u=r.getUrl();
                String path=u.getEncodedPath();
                if(u.toString().equals(origin+path)){
                    if(!origin.equals(SETUP) && !r.isForMainFrame() && path.matches("/(healthz|api/(connect|vault|logout))")) return null;
                    if(r.getMethod().equals("GET") && (r.isForMainFrame()?path.equals("/"):path.matches("/[a-z]+[.](js|svg|css)"))){
                        String file=path.equals("/")?(origin.equals(SETUP)?"start.html":"index.html"):path.substring(1);
                        String mime=file.endsWith(".js")?"application/javascript":file.endsWith(".svg")?"image/svg+xml":file.endsWith(".css")?"text/css":"text/html";
                        try{
                            Map<String,String> h=new HashMap<>();
                            h.put("Content-Security-Policy","default-src 'none'; script-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-src 'none'");
                            h.put("Cache-Control","no-store");
                            return new WebResourceResponse(mime,"UTF-8",200,"OK",h,getAssets().open(file));
                        }catch(IOException ignored){}
                    }
                }
                return new WebResourceResponse("text/plain","UTF-8",403,"Blocked",null,null);
            }
        });
        page.setWebChromeClient(new WebChromeClient(){
            @Override public boolean onShowFileChooser(WebView w,ValueCallback<Uri[]> cb,FileChooserParams p){
                if(picker!=null) picker.onReceiveValue(null);
                picker=cb;
                try{startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"),1);}
                catch(Exception e){picker=null;cb.onReceiveValue(null);}
                return true;
            }
            @Override public boolean onJsPrompt(WebView w,String url,String msg,String data,JsPromptResult result){
                if(!url.equals(origin+"/")){result.cancel();return true;}
                try{
                    switch(msg){
                        case "recipient": result.confirm(recipient());return true;
                        case "fill":
                            JSONObject row=new JSONObject(data);
                            fill(row.getString("user"),row.getString("pass"));break;
                        case "provider":
                            startActivity(new Intent(android.provider.Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE,Uri.parse("package:"+getPackageName())));break;
                        case "server":
                            URI u=new URI(data);
                            if(!"https".equals(u.getScheme()) || u.getHost()==null || u.getUserInfo()!=null || u.getRawQuery()!=null || u.getRawFragment()!=null || !u.getPath().matches("/?") || u.getPort()==0 || u.getPort()>65535 || u.getHost().equalsIgnoreCase("setup.invalid")) throw new Exception();
                            change("https://"+u.getRawAuthority());break;
                        case "reset": change(SETUP);break;
                        case "site":
                            Uri site=Uri.parse(data);
                            if(!Arrays.asList("http","https").contains(site.getScheme())||site.getHost()==null) throw new Exception();
                            startActivity(new Intent(Intent.ACTION_VIEW,site).addCategory(Intent.CATEGORY_BROWSABLE));break;
                        case "copy":
                            ClipData clip=ClipData.newPlainText("密码集",data);
                            PersistableBundle flags=new PersistableBundle();
                            flags.putBoolean("android.content.extra.IS_SENSITIVE",true);
                            copiedId=UUID.randomUUID().toString();
                            copiedAt=SystemClock.elapsedRealtime();
                            flags.putString("cn.mimaji.clip",copiedId);
                            timer.removeCallbacks(expireClip);
                            timer.postDelayed(expireClip,45000);
                            clip.getDescription().setExtras(flags);
                            getSystemService(ClipboardManager.class).setPrimaryClip(clip);break;
                        default: throw new Exception();
                    }
                    result.confirm("ok");
                }catch(Exception e){result.cancel();}
                return true;
            }
        });
        page.addJavascriptInterface(new Export(),"VaultExport");
        device=new Device(this,origin);
        page.addJavascriptInterface(device,"Device");
        page.loadUrl(origin+"/");
    }
    public final class Export {
        @JavascriptInterface public void save(String json){
            try{
                JSONObject box=new JSONObject(json);
                if(!"mimaji-1".equals(box.getString("format")) || !box.has("ct") || box.length()!=4) return;
                runOnUiThread(()->{
                    if(backup!=null||isFinishing())return;
                    backup=json;
                    try{startActivityForResult(new Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/json").putExtra(Intent.EXTRA_TITLE,"密码集-"+System.currentTimeMillis()+".json"),2);}
                    catch(Exception e){backup=null;notice("无法打开文件选择器");}
                });
            }catch(Exception ignored){}
        }
    }
    private void change(String next){
        if(switching)return;
        if(this instanceof FillActivity){finish();return;}
        switching=true;
        device.stop();device.forget();device.clearCache();
        page.post(()->CookieManager.getInstance().removeAllCookies(ok->{
            if(next.equals(SETUP))prefs.edit().clear().apply();
            else prefs.edit().putString("origin",next).apply();
            recreate();
        }));
    }
    void js(String code){if(page!=null)page.evaluateJavascript(code,null);}
    private void notice(String s){Toast.makeText(this,s,Toast.LENGTH_SHORT).show();}
    @Override protected void onActivityResult(int id,int status,Intent intent){
        super.onActivityResult(id,status,intent);
        Uri uri=status==RESULT_OK && intent!=null?intent.getData():null;
        if(uri!=null && !"content".equals(uri.getScheme()))uri=null;
        if(id==1 && picker!=null){picker.onReceiveValue(uri==null?null:new Uri[]{uri});picker=null;}
        if(id==2){
            String payload=backup;backup=null;
            if(uri==null||payload==null)return;
            final Uri dest=uri;
            new Thread(()->{
                try{
                    try(OutputStream stream=getContentResolver().openOutputStream(dest,"wt")){stream.write(payload.getBytes("UTF-8"));}
                    runOnUiThread(()->notice("已保存加密备份"));
                }catch(Exception e){runOnUiThread(()->notice("导出失败，请重试"));}
            }).start();
        }
    }
    private String copiedId;
    private final Runnable expireClip=()->{
        ClipboardManager cm=getSystemService(ClipboardManager.class);
        if(!hasWindowFocus())return;
        ClipDescription desc=cm.getPrimaryClipDescription();
        if(desc!=null && desc.getExtras()!=null && copiedId!=null &&
            copiedId.equals(desc.getExtras().getString("cn.mimaji.clip")))cm.clearPrimaryClip();
        copiedId=null;
    };
    private long copiedAt;
    @Override public void onWindowFocusChanged(boolean focus){
        super.onWindowFocusChanged(focus);
        if(focus && copiedId!=null && SystemClock.elapsedRealtime()-copiedAt>=45000)expireClip.run();
    }
    private long stopped;
    @Override protected void onStop(){
        super.onStop();device.stop();
        stopped=SystemClock.elapsedRealtime();
        timer.postDelayed(autoLock,30000);
        CookieManager.getInstance().flush();
    }
    @Override protected void onStart(){
        super.onStart();
        timer.removeCallbacks(autoLock);
        if(stopped!=0 && SystemClock.elapsedRealtime()-stopped>=30000)autoLock.run();
        stopped=0;
    }
    @Override public void onBackPressed(){
        page.evaluateJavascript("typeof androidBack==='function' && androidBack()",answer->{if(!"true".equals(answer)){if(this instanceof FillActivity)finish();else moveTaskToBack(true);}});
    }
    @Override protected void onDestroy(){
        timer.removeCallbacks(autoLock);
        ((ViewGroup)page.getParent()).removeView(page);
        timer.removeCallbacks(expireClip);
        device.stop();page.destroy();page=null;
        super.onDestroy();
    }
}
