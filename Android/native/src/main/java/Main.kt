package cn.mimaji.personal

import android.os.Bundle
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
import android.view.WindowManager
import android.content.*
import android.net.Uri
import android.util.Base64
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.input.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.*
import org.json.*
import java.net.*
import java.security.SecureRandom
import javax.crypto.*
import javax.crypto.spec.*
import javax.net.ssl.HttpsURLConnection
import java.util.UUID
import java.nio.ByteBuffer

private fun enc(b:ByteArray)=Base64.encodeToString(b,Base64.NO_WRAP)
private fun dec(s:String)=Base64.decode(s,Base64.DEFAULT)
private val rng=SecureRandom()
private fun password(n:Int,symbols:Boolean=true)=(1..n).map{("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"+if(symbols)"@!#-+" else "").let{it[rng.nextInt(it.length)]}}.joinToString("")
private fun JSONObject.text(k:String)=if(isNull(k)) "" else optString(k)
private fun JSONObject.title()=text("platform").ifBlank{text("name").ifBlank{text("user").ifBlank{"未命名"}}}
private fun JSONObject.rows()=getJSONArray("rows").let{a->List(a.length()){a.getJSONObject(it)}}
private fun otp(value:String,now:Long):String=runCatching{
 val u=if(value.startsWith("otpauth://totp/"))Uri.parse(value) else null
 val digits=u?.getQueryParameter("digits")?.toInt()?:6
 val period=u?.getQueryParameter("period")?.toInt()?:30
 val algo=u?.getQueryParameter("algorithm")?.uppercase()?:"SHA1"
 require(digits in 6..8 && period>0 && algo in listOf("SHA1","SHA256","SHA512"))
 var bits=0;var buf=0
 val raw=java.io.ByteArrayOutputStream()
 for(c in (u?.getQueryParameter("secret")?:value).uppercase().filterNot{it.isWhitespace()||it=='='}){
  val i="ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(c);require(i>=0)
  buf=(buf shl 5) or i;bits+=5
  if(bits>=8){bits-=8;raw.write(buf ushr bits)}
 }
 val mac=Mac.getInstance("Hmac"+algo)
 mac.init(SecretKeySpec(raw.toByteArray(),mac.algorithm))
 val hash=mac.doFinal(ByteBuffer.allocate(8).putLong(now/1000/period).array())
 (ByteBuffer.wrap(hash,hash.last().toInt() and 15,4).int and Int.MAX_VALUE).toString().padStart(digits,'0').takeLast(digits)
}.getOrDefault("")

private data class Reply(val body:String,val tag:String?,val cookie:String?)
@OptIn(ExperimentalLayoutApi::class,ExperimentalMaterial3Api::class)
open class Main:ComponentActivity(){
 open fun recipient()=""
 open fun fill(user:String,pass:String){}
 private val prefs by lazy{getSharedPreferences("profile",0)}
 private var host by mutableStateOf("")
 private lateinit var device:Device
 private var session:String?=null
 private var box by mutableStateOf<JSONObject?>(null)
 private var db by mutableStateOf<JSONObject?>(null)
 private var key:ByteArray?=null
 private var tag by mutableStateOf("")
 private var busy by mutableStateOf(false)
 private var message by mutableStateOf("")
 private var needCode by mutableStateOf(false)
 private var epoch by mutableIntStateOf(0)
 private var work:Job?=null
 private var last=0L
 private var token=""
 private var quick by mutableStateOf(false)
 private var readOnly by mutableStateOf(true)
 private var editing by mutableStateOf<JSONObject?>(null)
 private var editTag=""
 private var selected by mutableStateOf("")
 private var revealed by mutableStateOf(false)
 private fun lock(){
  epoch++;work?.cancel();device.stop();token="";db=null;key=null;editing=null;selected="";revealed=false;busy=false;message=""
 }
 override fun onStop(){super.onStop();lock()}
 override fun onUserInteraction(){super.onUserInteraction();last=System.currentTimeMillis()}
 override fun onCreate(state:Bundle?){
  super.onCreate(state);enableEdgeToEdge();window.isNavigationBarContrastEnforced=false
  window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
  host=prefs.getString("origin","").orEmpty()
  if(host=="https://setup.invalid")host=""
  device=Device(this,host);quick=host.isNotEmpty()&&device.enabled()
  if(host.isNotEmpty()){cache();runJob{sync()}}
  setContent{
   MaterialTheme(colorScheme=if(isSystemInDarkTheme())darkColorScheme(primary=Color(0xff96beff)) else lightColorScheme(primary=Color(0xff1865d7),background=Color(0xffeff4fc))){
    androidx.compose.runtime.key(epoch){Surface(Modifier.fillMaxSize(),color=MaterialTheme.colorScheme.background){
     val dark=isSystemInDarkTheme()
     val palette=if(dark)listOf(0xff202139,0xff121923,0xff101621) else listOf(0xffdceaff,0xffeff4fd,0xfff2f5fc)
     Box(Modifier.fillMaxSize().background(Brush.verticalGradient(palette.map{Color(it)})).drawBehind{
      drawRect(Brush.radialGradient(listOf(Color(0x2430daff),Color.Transparent),Offset.Zero,310.dp.toPx()))
      drawRect(Brush.radialGradient(listOf(Color(0x236b66ff),Color.Transparent),Offset(size.width,0f),320.dp.toPx()))
     },contentAlignment=Alignment.TopCenter){
      if(db==null)Gate() else Library(db!!)
      Box(Modifier.align(Alignment.BottomCenter).navigationBarsPadding().imePadding().padding(bottom=92.dp)){Notice()}
     }
    }}
   }
  }
  lifecycleScope.launch{
   while(isActive){delay(12000);val data=db?:continue
    if(System.currentTimeMillis()-last>data.optInt("timeout",5).coerceIn(1,30)*60000L)lock()
    else if(!busy&&!readOnly&&editing==null)runJob{sync()}
   }
  }
 }
 private fun cache(){box=runCatching{JSONObject(device.read()).getJSONObject("box")}.getOrNull()}
 private fun runJob(action:suspend ()->Unit){
  if(busy)return
  busy=true;message=""
  val id=epoch
  work=lifecycleScope.launch{
   try{action()}catch(e:Exception){if(epoch==id)message=if(e is IllegalStateException)e.message.orEmpty() else "操作未完成，请检查网络、HTTPS 和主密码"}
   finally{if(epoch==id)busy=false}
  }
 }
 private suspend fun request(path:String,body:String?=null,base:String?=null,server:String=host):Reply{
  val sid=session
  return withContext(Dispatchers.IO){
   val c=URL(server+path).openConnection() as HttpsURLConnection
   try{
    c.connectTimeout=12000;c.readTimeout=15000;c.instanceFollowRedirects=false;c.useCaches=false
    c.setRequestProperty("X-Mimaji","1")
    if(server==host&&sid!=null)c.setRequestProperty("Cookie",sid)
    if(base!=null)c.setRequestProperty("If-Match",base)
    if(body!=null){
     c.requestMethod=if(base==null)"POST" else "PUT";c.doOutput=true
     c.outputStream.use{it.write(body.toByteArray())}
    }
    when(c.responseCode){
     200,204->Reply(c.inputStream.bufferedReader().use{it.readText()},c.getHeaderField("ETag"),c.getHeaderField("Set-Cookie")?.substringBefore(';'))
     401->error("请验证设备访问码")
     412->error("其他设备已修改，请保留本次内容，返回后同步")
     else->error("服务响应 "+c.responseCode)
    }
   }finally{c.disconnect()}
  }
 }
 private fun decrypt(b:JSONObject,k:ByteArray):JSONObject{
  require(b.getString("format")=="mimaji-1")
  val c=Cipher.getInstance("AES/GCM/NoPadding")
  c.init(Cipher.DECRYPT_MODE,SecretKeySpec(k,"AES"),GCMParameterSpec(128,dec(b.getString("iv"))))
  return JSONObject(String(c.doFinal(dec(b.getString("ct"))),Charsets.UTF_8)).also{it.rows()}
 }
 private suspend fun sync(code:String?=null){
  try{
   if(code!=null)session=request("/api/connect",code.trim()).cookie
   val r=request("/api/vault")
   check(!r.tag.isNullOrBlank()){"请先在网页创建密码库"}
   val next=JSONObject(r.body)
   if(box!=null && box!!.text("salt")!=next.text("salt")){
    device.forget();quick=false;device.clearCache();lock()
   }
   val k=key
   if(k!=null && tag!=r.tag){db=withContext(Dispatchers.Default){decrypt(next,k)};device.cache(next.toString())}
   box=next;tag=r.tag;readOnly=false;needCode=false
  }catch(e:Exception){
   if(e is CancellationException)throw e
   readOnly=true;needCode=e.message=="请验证设备访问码";throw e
  }
 }
 private fun unlock(pass:String,raw:ByteArray?=null)=runJob{
  val b=box?:error("请先连接")
  val (k,data)=withContext(Dispatchers.Default){
   val k=raw?:SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(PBEKeySpec(pass.toCharArray(),dec(b.getString("salt")),600000,256)).encoded
   k to decrypt(b,k)
  }
  key=k;db=data;last=System.currentTimeMillis();if(!readOnly)device.cache(b.toString())
 }
 fun verified(id:String,value:String){
  if(id!=token || id.isEmpty())return
  token="";quick=device.enabled()
  if(value.isEmpty())message="验证已取消或不可用" else if(value!="ok")unlock("",dec(value))
 }
 private fun save(item:JSONObject,base:String=tag,done:()->Unit={})=runJob{
  check(!readOnly&&base.isNotEmpty()&&base==tag){"请同步后再编辑"}
  val data=JSONObject(db!!.toString());val arr=data.getJSONArray("rows")
  val i=data.rows().indexOfFirst{it.text("uid")==item.text("uid")}
  val old=if(i>=0)arr.getJSONObject(i).text("pass") else ""
  val row=JSONObject(item.toString()).put("changed",System.currentTimeMillis())
  if(old.isNotEmpty()&&old!=row.text("pass")){
   val hist=JSONArray().put(JSONObject().put("name","历史密码").put("value",old).put("secret",true))
   row.optJSONArray("history")?.let{a->repeat(a.length()){hist.put(a.get(it))}}
   row.put("history",hist)
  }
  if(i<0)arr.put(row) else arr.put(i,row)
  val c=Cipher.getInstance("AES/GCM/NoPadding")
  c.init(Cipher.ENCRYPT_MODE,SecretKeySpec(key!!,"AES"))
  val next=JSONObject(box!!.toString()).put("iv",enc(c.iv)).put("ct",enc(c.doFinal(data.toString().toByteArray())))
  val r=request("/api/vault",next.toString(),base)
  tag=r.tag?:error("请重新同步");box=next;db=data;device.cache(next.toString());editing=null;done();message="已保存"
 }
 private fun copy(value:String){
  val clip=ClipData.newPlainText("密码集",value)
  val id=UUID.randomUUID().toString()
  clip.description.extras=android.os.PersistableBundle().apply{putBoolean("android.content.extra.IS_SENSITIVE",true);putString("id",id)}
  val manager=getSystemService(ClipboardManager::class.java)
  window.decorView.performHapticFeedback(android.view.HapticFeedbackConstants.VIRTUAL_KEY);manager.setPrimaryClip(clip);message="已复制"
  lifecycleScope.launch{delay(45000);if(manager.primaryClipDescription?.extras?.getString("id")==id)manager.clearPrimaryClip()}
 }
 private fun fresh(kind:String="登录账号")=JSONObject().put("uid",UUID.randomUUID().toString()).put("kind",kind)
 private val marks by lazy { JSONObject(assets.open("marks.json").bufferedReader().use{it.readText()}) }
 private val aliases by lazy { marks.keys().asSequence().filterNot{it.startsWith("@")}.flatMap{id->marks.getJSONArray(id).getString(0).split('|').map{it to id}}.sortedByDescending{it.first.length}.toList() }
 private val images=android.util.LruCache<String,ImageBitmap>(80)
 private fun image(id:String):ImageBitmap{
  images.get(id)?.let{return it}
  val bytes=dec(marks.getJSONArray(id).getString(1))
  return android.graphics.BitmapFactory.decodeByteArray(bytes,0,bytes.size).asImageBitmap().also{images.put(id,it)}
 }
 private val ocean=Brush.linearGradient(listOf(Color(0xff46adff),Color(0xff2266ed),Color(0xff5952db)))
 private val surfaceColor:Color @Composable get()=if(isSystemInDarkTheme())Color(0xff212938) else Color.White.copy(alpha=.91f)
 private val subdued:Color @Composable get()=if(isSystemInDarkTheme())Color(0xffbac6da) else Color(0xff637089)
 private val accent:Color @Composable get()=MaterialTheme.colorScheme.primary
 @Composable private fun Glyph(id:String,n:Int=21,color:Color=LocalContentColor.current,label:String?=null){
  Icon(image("@"+id),label,Modifier.size(n.dp),tint=color)
 }
 @Composable private fun Mark(r:JSONObject,n:Int=45){
  val title=r.title()
  val id=remember(title,r.text("icon"),r.text("link")){
   val u=r.text("link").lowercase();val t=title.lowercase()
   r.text("icon").takeIf{it.isNotEmpty()&&marks.has(it)}?:aliases.firstOrNull{(a,_)->t==a || a.length>=2 && (t.startsWith(a)||u.contains("."+a+".")||u.contains("//"+a+".")||a.contains('.')&&u.contains(a))}?.second
  }
  val colors=listOf(0xff5665db,0xff109d94,0xff317af4,0xff9556d9,0xffef8124,0xffdc5075)
  val tone=Color(colors[title.first().code%colors.size])
  Box(Modifier.size(n.dp).shadow(2.dp,RoundedCornerShape(30),ambientColor=Color.Black.copy(.1f)).background(tone),contentAlignment=Alignment.Center){
   if(id!=null)Image(image(id),null,Modifier.fillMaxSize())
   else if(r.text("kind")=="生成的密码")Glyph("Dices",n/2,Color.White)
   else Text(title.take(1).uppercase(),fontSize=(n*.44).sp,color=Color.White,fontWeight=FontWeight.Bold)
  }
 }
 @Composable private fun Jewel(size:Int){
  Box(Modifier.size(size.dp).shadow(12.dp,RoundedCornerShape(30),spotColor=Color(0xff4089ff)).background(ocean),contentAlignment=Alignment.Center){
   Canvas(Modifier.fillMaxSize()){drawCircle(Color.White.copy(.18f),radius=this.size.width*.8f,center=Offset(this.size.width*.16f,-this.size.height*.26f))}
   Glyph("KeyRound",(size*.58).toInt(),Color.White)
  }
 }
 @Composable private fun Panel(modifier:Modifier=Modifier,content:@Composable ColumnScope.()->Unit){
  Column(modifier.fillMaxWidth().clip(RoundedCornerShape(23.dp)).background(surfaceColor),content=content)
 }
 @Composable private fun Round(id:String,label:String,filled:Boolean=false,enabled:Boolean=true,action:()->Unit){
  Box(Modifier.size(44.dp).clip(CircleShape).then(if(filled&&enabled)Modifier.background(ocean) else Modifier.background(surfaceColor)).clickable(enabled=enabled,onClick=action),contentAlignment=Alignment.Center){
   Glyph(id,if(filled)24 else 21,if(!enabled)subdued else if(filled)Color.White else LocalContentColor.current,label)
  }
 }
 @Composable private fun Input(title:String,value:String,secret:Boolean=false,change:(String)->Unit){
  val search=title.startsWith("搜索")
  val focus=androidx.compose.ui.platform.LocalFocusManager.current
  val keyboard=androidx.compose.ui.platform.LocalSoftwareKeyboardController.current
  Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(surfaceColor).heightIn(min=if(search)48.dp else 56.dp).padding(horizontal=15.dp),verticalAlignment=Alignment.CenterVertically){
   if(search){Glyph("Search",20,subdued);Spacer(Modifier.width(10.dp))}
   BasicTextField(value,change,Modifier.weight(1f).padding(vertical=10.dp),singleLine=title!="备注",
    textStyle=MaterialTheme.typography.bodyLarge.copy(color=LocalContentColor.current),cursorBrush=SolidColor(accent),
    keyboardOptions=KeyboardOptions(keyboardType=if(secret)KeyboardType.Password else KeyboardType.Text,autoCorrectEnabled=false,imeAction=if(title=="备注")ImeAction.Default else ImeAction.Done),
    keyboardActions=KeyboardActions(onDone={keyboard?.hide();focus.clearFocus()}),
    visualTransformation=if(secret)PasswordVisualTransformation() else VisualTransformation.None,
    decorationBox={inner->Column{
     if(!search&&value.isNotEmpty())Text(title,color=subdued,fontSize=12.sp)
     Box{if(value.isEmpty())Text(title,color=subdued,fontSize=15.sp);inner()}
    }})
   if(search&&value.isNotEmpty())IconButton(onClick={change("")}){Glyph("X",18,subdued,"清空")}
  }
 }
 @Composable private fun Notice(){
  if(message.isNotEmpty()){
   LaunchedEffect(message){delay(3400);message=""}
   Surface(shape=CircleShape,color=MaterialTheme.colorScheme.inverseSurface,contentColor=MaterialTheme.colorScheme.inverseOnSurface){
    Text(message,Modifier.padding(horizontal=18.dp,vertical=10.dp),fontSize=14.sp)
   }
  }
 }
 @Composable private fun Gate(){
  var address by remember{mutableStateOf(host)}
  var setup by remember{mutableStateOf(host.isEmpty())}
  var code by remember{mutableStateOf("")}
  var pass by remember{mutableStateOf("")}
  Column(Modifier.fillMaxSize().safeDrawingPadding().imePadding().verticalScroll(rememberScrollState()).padding(22.dp),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(16.dp,Alignment.CenterVertically)){
   Column(Modifier.widthIn(max=420.dp).fillMaxWidth().clip(RoundedCornerShape(34.dp)).background(surfaceColor.copy(.64f)).padding(horizontal=22.dp,vertical=30.dp),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(15.dp)){
   Jewel(82)
   Text(if(setup)"连接密码集" else "密码集",fontSize=28.sp,fontWeight=FontWeight.Bold)
   if(setup){
    Text("首次连接后，会记住这台服务器。",color=subdued,fontSize=14.sp)
    Input("密码集 HTTPS 地址",address){address=it}
    if(host.isNotEmpty())Text("切换服务将清除本机旧缓存和快捷解锁",fontSize=13.sp,color=subdued)
    Button(modifier=Modifier.fillMaxWidth().height(50.dp),onClick={runJob{
     val a=address.trim().trimEnd('/')
     val u=URI(if(a.contains("://"))a else "https://"+a)
     check(u.scheme=="https" && u.host!=null && u.path.isNullOrEmpty() && u.userInfo==null && u.query==null && u.fragment==null){"请填写 HTTPS 根地址"}
     val target=u.toString()
     check(request("/healthz",server=target).body.trim()=="ok"){"服务地址不正确"}
     if(target!=host){
      device.forget();device.clearCache();session=null;quick=false;box=null;tag="";host=target;device=Device(this@Main,host)
      prefs.edit().putString("origin",host).apply()
     }
     setup=false;sync()
    }},enabled=!busy){Text("连接 NAS")}
    if(host.isNotEmpty())TextButton(onClick={setup=false}){Text("取消")}
   }else{
    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(6.dp)){Glyph("ShieldCheck",18,accent);Text(host,color=subdued,fontSize=14.sp,maxLines=2,overflow=TextOverflow.Ellipsis)}
    if(needCode){
     Input("设备访问码",code,true){code=it}
     Button(onClick={val s=code;code="";runJob{sync(s)}},enabled=!busy){Text("验证设备")}
    }
    if(box!=null){
     if(readOnly)Text("离线副本 · 只读")
     Input("主密码",pass,true){pass=it}
     Button(onClick={if(pass.isEmpty())message="请输入主密码" else{unlock(pass);pass=""}},enabled=!busy,modifier=Modifier.fillMaxWidth().height(50.dp)){Text("解锁")}
     if(quick)TextButton(onClick={token=UUID.randomUUID().toString();device.verify("",token)},enabled=!busy){Text("指纹或面容解锁")}
    }
    if(readOnly)TextButton(onClick={runJob{sync()}}){Text("重新连接")}
    TextButton(onClick={setup=true;pass="";code=""},enabled=!busy){Text("切换服务器")}
   }
   if(busy)CircularProgressIndicator(Modifier.size(22.dp))
   }
   Text("密码集  ·  2.0.1",fontSize=13.sp,color=subdued)
  }
 }
 @Composable private fun Library(data:JSONObject){
  var tab by remember{mutableIntStateOf(0)}
  var query by remember{mutableStateOf("")}
  var filter by remember{mutableStateOf("全部")}
  var name by remember{mutableStateOf("")}
  var size by remember{mutableIntStateOf(20)}
  var generated by remember{mutableStateOf(password(20))}
  var tick by remember{mutableLongStateOf(System.currentTimeMillis())}
  val all=remember(data){data.rows()}
  val groups=all.map{it.text("group")}.filter{it.isNotEmpty()}.distinct()
  val current=all.find{it.text("uid")==selected}
  val edit=editing
  val tabs=listOf("密码","验证码","生成器","我的")
  fun back(){when{edit!=null->editing=null;selected!=""->selected="";query!=""->query="";else->tab=0};revealed=false}
  BackHandler(edit!=null||selected!=""||tab!=0||query!=""){if(!busy)back()}
  LaunchedEffect(tab,selected){if(tab==1||selected!="")while(true){tick=System.currentTimeMillis();delay(1000)}}
  val activeIcon=listOf("KeyRound","Timer","Dices","UserRound")
  val focus=androidx.compose.ui.platform.LocalFocusManager.current
  var symbols by remember{mutableStateOf(true)}
  var alphabetical by remember{mutableStateOf(false)}
  var menu by remember{mutableStateOf(false)}
  fun roll(){generated=password(size,symbols)}
  val filtered=remember(data,filter,query,tab,alphabetical){
    all.filter{r->
       (r.optLong("trash")>0)==(tab==0&&filter=="回收站") && when(tab){
        1->r.text("totp").isNotBlank()
        2->r.text("kind")=="生成的密码"
        else->(filter=="全部"||filter=="回收站"||filter=="收藏"&&r.optBoolean("fav")||r.text("group")==filter)&&listOf("name","platform","user","link","group","tags").any{r.text(it).contains(query,true)}
       }
    }.let{if(alphabetical)it.sortedBy{r->r.title().lowercase()} else it}
  }
  val listState=rememberLazyListState()
  LaunchedEffect(tab,query,filter){listState.scrollToItem(0)}
  Scaffold(containerColor=Color.Transparent,modifier=Modifier.imePadding(),bottomBar={
   if(edit==null&&current==null&&!WindowInsets.isImeVisible){
    Box(Modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal=16.dp,vertical=9.dp),contentAlignment=Alignment.Center){
     Row(Modifier.widthIn(max=440.dp).fillMaxWidth().shadow(6.dp,CircleShape,spotColor=Color(0x33244a90)).background(surfaceColor).padding(5.dp)){
      tabs.forEachIndexed{i,title->
       val on=tab==i
       val color=if(on)accent else subdued
       Column(Modifier.weight(1f).clip(CircleShape).background(if(on)accent.copy(.11f) else Color.Transparent)
        .clickable{focus.clearFocus();tab=i;query="";revealed=false}.padding(vertical=7.dp),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(3.dp)){
        Glyph(activeIcon[i],22,color)
        Text(title,fontSize=12.sp,lineHeight=16.sp,fontWeight=if(on)FontWeight.Bold else FontWeight.Medium,color=color,maxLines=1)
       }
      }
     }
    }
   }
  }){padding->
   val inner=edit!=null||current!=null
   Column(Modifier.padding(padding).widthIn(max=660.dp).fillMaxSize().padding(horizontal=18.dp)){
    Row(Modifier.fillMaxWidth().padding(top=10.dp,bottom=12.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)){
     if(inner)Round("ChevronLeft","返回"){if(!busy)back()}
     Text(when{edit!=null->if(all.any{it.text("uid")==edit.text("uid")})"编辑记录" else "新建记录";current!=null->"账号详情";tab==0->"密码集";tab==2->"密码生成器";else->tabs[tab]},Modifier.weight(1f),fontSize=if(inner)21.sp else 30.sp,lineHeight=36.sp,letterSpacing=(-.6).sp,fontWeight=FontWeight.Bold,maxLines=1)
     if(inner||tab==2)Round(if(revealed)"Eye" else "EyeOff","显示或隐藏"){revealed=!revealed}
     if(tab==3&&!inner)Round("RefreshCw","同步",enabled=!busy){runJob{sync()}}
     if(current!=null&&edit==null)Round("Pencil","编辑",enabled=!readOnly&&!busy){editTag=tag;editing=JSONObject(current.toString())}
     if(tab==0&&!inner){
      Box{
       Round("Ellipsis","更多"){menu=true}
       DropdownMenu(menu,{menu=false}){
        DropdownMenuItem(text={Text(if(alphabetical)"恢复原顺序" else "按名称排序")},onClick={alphabetical=!alphabetical;menu=false},leadingIcon={Glyph("ArrowUpDown")})
        DropdownMenuItem(text={Text("回收站")},onClick={filter="回收站";query="";menu=false},leadingIcon={Glyph("Trash2")})
        DropdownMenuItem(text={Text("立即同步")},onClick={menu=false;runJob{sync()}},leadingIcon={Glyph("RefreshCw")})
        DropdownMenuItem(text={Text("立即锁定")},onClick={lock()},leadingIcon={Glyph("Lock")})
       }
      }
      Round("Plus","新建",true,!readOnly&&!busy){editTag=tag;editing=fresh()}
     }
     if(!inner&&tab==1)Round("Lock","锁定"){lock()}
    }
    if(readOnly)Text("离线只读",color=subdued,fontSize=13.sp)
    when{
     edit!=null->Editor(edit,groups)
     current!=null->Detail(current,tick)
     tab==3->Profile(all.count{it.optLong("trash")==0L})
     else->{
      if(tab==0){
       Input("搜索账号、名称或网站",query){query=it}
       Row(Modifier.horizontalScroll(rememberScrollState()).padding(vertical=14.dp),horizontalArrangement=Arrangement.spacedBy(8.dp)){
        (listOf("全部","收藏")+(if(filter=="回收站")listOf("回收站") else emptyList())+groups).distinct().forEach{g->
         val on=filter==g
         Row(Modifier.clip(CircleShape).background(if(on)accent else surfaceColor).clickable{filter=g}.padding(horizontal=16.dp,vertical=8.dp),horizontalArrangement=Arrangement.spacedBy(5.dp),verticalAlignment=Alignment.CenterVertically){
          val fg=if(on)MaterialTheme.colorScheme.onPrimary else LocalContentColor.current
          if(g=="收藏"||g=="回收站")Glyph(if(g=="收藏")"Star" else "Trash2",15,fg)
          Text(g,fontSize=14.sp,lineHeight=20.sp,color=fg,fontWeight=FontWeight.Medium)
         }
        }
       }
      }
      LazyColumn(state=listState,modifier=Modifier.weight(1f,false).graphicsLayer{compositingStrategy=CompositingStrategy.Offscreen}.drawWithContent{
       drawContent()
       if(listState.canScrollForward)drawRect(Brush.verticalGradient(listOf(Color.Black,Color.Transparent),startY=this.size.height-30.dp.toPx(),endY=this.size.height),blendMode=BlendMode.DstIn)
      },contentPadding=PaddingValues(bottom=14.dp)){
       if(tab==2){
        item{
         Column(Modifier.fillMaxWidth().padding(bottom=17.dp).clip(RoundedCornerShape(26.dp)).background(ocean).drawBehind{
          repeat(4){drawCircle(Color.White.copy(.16f),radius=(62+it*24).dp.toPx(),center=Offset(this.size.width*.94f,0f),style=Stroke(1.dp.toPx()))}
         }.padding(20.dp),verticalArrangement=Arrangement.spacedBy(14.dp)){
          Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)){
           Glyph("KeyRound",19,Color.White)
           Text("随机密码",Modifier.weight(1f),color=Color.White,fontWeight=FontWeight.Medium)
           IconButton(onClick={roll()},modifier=Modifier.background(Color.White.copy(.18f),CircleShape)){Glyph("RefreshCw",19,Color.White,"重新生成")}
          }
          Text(if(revealed)generated else "•••• •••• •••• ••••",color=Color.White,fontSize=21.sp,lineHeight=28.sp,fontFamily=FontFamily.Monospace,fontWeight=FontWeight.Bold)
          Button(onClick={copy(generated)},modifier=Modifier.fillMaxWidth().height(46.dp),colors=ButtonDefaults.buttonColors(containerColor=Color.White,contentColor=Color(0xff2065e7))){
           Glyph("Copy",18);Spacer(Modifier.width(8.dp));Text("复制密码")
          }
         }
        }
        item{
         Panel{
          Column(Modifier.padding(horizontal=18.dp,vertical=12.dp)){
           Row{Text("密码长度",Modifier.weight(1f));Text(size.toString(),color=accent,fontWeight=FontWeight.Bold)}
           Slider(value=size.toFloat(),onValueChange={if(size!=it.toInt()){size=it.toInt();roll()}},valueRange=12f..64f,
            thumb={Box(Modifier.size(25.dp).shadow(4.dp,CircleShape).background(Color.White).border(1.dp,subdued.copy(.10f),CircleShape))},
            track={state->
             Box(Modifier.fillMaxWidth().height(6.dp).clip(CircleShape).background(accent.copy(.14f))){
              Box(Modifier.fillMaxHeight().fillMaxWidth((state.value-12f)/52f).background(accent))
             }
            })
           DividerLine()
           Row(verticalAlignment=Alignment.CenterVertically){
            Text("包含特殊符号",Modifier.weight(1f));Switch(symbols,{symbols=it;roll()})
           }
          }
         }
        }
        item{
         Row(Modifier.fillMaxWidth().padding(vertical=16.dp).clip(RoundedCornerShape(18.dp)).background(surfaceColor).padding(end=9.dp),verticalAlignment=Alignment.CenterVertically){
          Box(Modifier.weight(1f)){Input("记录名称（可选）",name){name=it}}
          Button(onClick={focus.clearFocus();save(fresh("生成的密码").put("platform",name.ifBlank{"随机密码"}).put("pass",generated)){name="";roll()}},enabled=!busy&&!readOnly){Text("保存")}
         }
        }
        if(filtered.isNotEmpty())item{SectionLabel("已保存 · "+filtered.size)}
       }
       if(filtered.isEmpty()&&tab!=2)item{
        Column(Modifier.fillMaxWidth().padding(vertical=54.dp),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(14.dp)){
         Box(Modifier.background(accent.copy(.09f),CircleShape).padding(20.dp)){Glyph(if(tab==1)"Timer" else "SearchX",32,accent)}
         Text(if(tab==1)"暂无验证码" else "暂无记录",fontWeight=FontWeight.Bold)
         Text(if(tab==1)"在账号编辑页添加验证码密钥" else if(query.isEmpty())"点右上角加号创建记录" else "试试其他名称或账号",color=subdued,fontSize=14.sp)
        }
       }
       itemsIndexed(filtered,key={_,r->r.text("uid")}){i,r->
        val top=if(i==0||tab==1)23.dp else 0.dp
        val bottom=if(i==filtered.lastIndex||tab==1)23.dp else 0.dp
        Column(Modifier.padding(bottom=if(tab==1)14.dp else 0.dp).clip(RoundedCornerShape(top,top,bottom,bottom)).background(surfaceColor)){
         Row(Modifier.fillMaxWidth().clickable{focus.clearFocus();selected=r.text("uid");revealed=false}.heightIn(min=74.dp).padding(start=15.dp,end=6.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(13.dp)){
          Mark(r)
          Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(3.dp)){
           Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(5.dp)){
            Text(r.title(),Modifier.weight(1f,false),fontSize=17.sp,fontWeight=FontWeight.SemiBold,maxLines=1,overflow=TextOverflow.Ellipsis)
            if(r.optBoolean("fav"))Icon(Icons.Default.Star,"收藏",Modifier.size(16.dp),tint=Color(0xffffab28))
           }
           val sub=listOf("user","name","group","kind").map{r.text(it)}.firstOrNull{it.isNotEmpty()&&it!=r.title()}
           if(sub!=null)Text(sub,fontSize=14.sp,lineHeight=19.sp,color=subdued,maxLines=1,overflow=TextOverflow.Ellipsis)
          }
          if(tab!=1&&r.text("pass").isNotEmpty())IconButton(onClick={copy(r.text("pass"))}){Glyph("Copy",19,subdued,"复制密码")}
          else Box(Modifier.size(44.dp),contentAlignment=Alignment.Center){Glyph("ChevronRight",18,subdued)}
         }
         if(tab==1){DividerLine(16);Otp(r,tick)}
         else if(i<filtered.lastIndex)DividerLine(73)
        }
       }
      }
     }
    }
   }
  }
 }
 @Composable private fun DividerLine(left:Int=0){HorizontalDivider(Modifier.padding(start=left.dp),thickness=.6.dp,color=subdued.copy(.15f))}
 @Composable private fun SectionLabel(s:String){Text(s,Modifier.padding(start=6.dp,bottom=10.dp),color=subdued,fontSize=14.sp,fontWeight=FontWeight.SemiBold)}
 @Composable private fun Otp(r:JSONObject,tick:Long){
  val secret=r.text("totp")
  val code=otp(secret,tick)
  val period=runCatching{Uri.parse(secret).getQueryParameter("period")?.toInt()}.getOrNull()?.coerceAtLeast(1)?:30
  val left=period-(tick/1000%period).toInt()
  val col=if(left<=5)Color(0xffee8024) else accent
  Row(Modifier.fillMaxWidth().clickable(enabled=code.isNotEmpty()){copy(code)}.padding(17.dp),verticalAlignment=Alignment.CenterVertically){
   Text(if(code.isEmpty())"请检查验证码密钥" else code.take(code.length/2)+" "+code.drop(code.length/2),Modifier.weight(1f),fontSize=if(code.isEmpty())15.sp else 29.sp,color=col,fontWeight=FontWeight.Bold,letterSpacing=1.sp)
   Box(contentAlignment=Alignment.Center){
    CircularProgressIndicator(progress={left.toFloat()/period},modifier=Modifier.size(36.dp),strokeWidth=3.dp,color=col,trackColor=col.copy(.12f))
    Text(left.toString(),fontSize=12.sp,color=col)
   }
  }
 }
 @Composable private fun Option(icon:String,label:String,c:Long,action:()->Unit){
  Row(Modifier.fillMaxWidth().clickable(onClick=action).padding(16.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)){
   Box(Modifier.size(32.dp).background(Color(c),RoundedCornerShape(10.dp)),contentAlignment=Alignment.Center){Glyph(icon,19,Color.White)}
   Text(label,Modifier.weight(1f));Glyph("ChevronRight",17,subdued)
  }
 }
 @Composable private fun Profile(total:Int){
  Column(Modifier.verticalScroll(rememberScrollState()),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(17.dp)){
   Panel{
    Row(Modifier.padding(18.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(14.dp)){
     Jewel(56)
     Column(Modifier.weight(1f)){Text("我的 NAS",fontSize=20.sp,fontWeight=FontWeight.Bold);Text("$total 条记录",color=subdued,fontSize=14.sp)}
     Text(if(readOnly)"离线" else "已连接",fontSize=13.sp,color=if(readOnly)subdued else Color(0xff0da879))
    }
   }
   Panel{
    Column(Modifier.padding(17.dp)){Text("服务器",color=subdued,fontSize=13.sp);Text(host)}
    DividerLine(16);Row(Modifier.fillMaxWidth().padding(16.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)){Glyph("Clock",19,subdued);Text("自动锁定",Modifier.weight(1f));Text((db?.optInt("timeout",5)?:5).toString()+" 分钟",color=subdued)}
   }
   Panel{
    Option("Fingerprint",if(quick)"关闭生物识别" else "启用生物识别",0xff6c60ed){if(quick){device.forget();quick=false}else{token=UUID.randomUUID().toString();device.verify(enc(key!!),token)}}
    DividerLine(60);Option("KeyRound","系统自动填充",0xff347ef6){runCatching{startActivity(Intent(android.provider.Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE,Uri.parse("package:"+packageName)))}.onFailure{message="请在系统设置中选择密码集"}}
   }
   TextButton(onClick={lock()},modifier=Modifier.fillMaxWidth().height(54.dp).background(surfaceColor,RoundedCornerShape(18.dp))){Glyph("Lock",19,Color.Red);Text(" 立即锁定",color=Color.Red)}
   Text("密码集  ·  2.0.1",color=subdued,fontSize=13.sp)
  }
 }
 @Composable private fun Detail(r:JSONObject,tick:Long){
  val u=Uri.parse(r.text("link"))
  Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical=12.dp),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(16.dp)){
   Mark(r,76)
   Text(r.title(),fontSize=23.sp,fontWeight=FontWeight.Bold)
   Row(horizontalArrangement=Arrangement.spacedBy(12.dp)){
    if(!readOnly)IconButton(enabled=!busy,onClick={save(JSONObject(r.toString()).put("fav",!r.optBoolean("fav")))},modifier=Modifier.background(surfaceColor,CircleShape)){
     if(r.optBoolean("fav"))Icon(Icons.Default.Star,"取消收藏",tint=Color(0xffffab28)) else Glyph("Star",21,Color(0xffec9a17),"收藏")
    }
    if(u.scheme in listOf("http","https")&&u.host!=null&&u.userInfo==null)Round("Globe","打开网站"){runCatching{startActivity(Intent(Intent.ACTION_VIEW,u))}}
    if(r.text("pass")!="")Round("Copy","复制密码"){copy(r.text("pass"))}
   }
   if(recipient().isNotEmpty())Button(onClick={fill(r.text("user"),r.text("pass"))}){Text("填入 "+recipient())}
   Panel{
    val active=fields.filter{(k,_)->k!="platform"&&k!="totp"&&r.text(k).isNotEmpty()}
    for((k,t) in active){
     if(k!=active.keys.first())DividerLine(16)
     Value(t,r.text(k),k=="pass"||k=="totp")
    }
   }
   if(r.text("totp")!="")Panel{Otp(r,tick)}
   for(k in listOf("fields","refs","history")){
    val a=r.optJSONArray(k)?:continue
    if(a.length()>0)Panel{for(i in 0 until a.length()){val f=a.getJSONObject(i);Value(f.text("name"),f.text("value"),true)}}
   }
   if(!readOnly)TextButton(enabled=!busy,onClick={save(JSONObject(r.toString()).put("trash",if(r.optLong("trash")==0L)System.currentTimeMillis() else 0L)){selected=""}},modifier=Modifier.fillMaxWidth().background(surfaceColor,RoundedCornerShape(18.dp))){Text(if(r.optLong("trash")==0L)"移入回收站" else "恢复",color=MaterialTheme.colorScheme.error)}
  }
 }
 @Composable private fun Value(title:String,value:String,secret:Boolean){
  Row(Modifier.fillMaxWidth().clickable{copy(value)}.padding(16.dp),verticalAlignment=Alignment.CenterVertically){
   Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(6.dp)){Text(title,color=subdued,fontSize=13.sp);Text(if(secret&&!revealed)"••••••••••••" else value)}
   Glyph("Copy",19,subdued,"复制")
  }
 }
 private val fields=mapOf("platform" to "平台","user" to "账号","pass" to "密码","link" to "网址","name" to "名称","group" to "分组","totp" to "验证码密钥","tags" to "标签","note" to "备注")
 @Composable private fun Editor(r:JSONObject,groups:List<String>){
  var item by remember(r){mutableStateOf(r)}
  Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom=15.dp),verticalArrangement=Arrangement.spacedBy(13.dp)){
   Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center){Mark(item,62)}
   for(list in listOf(fields.entries.take(4),fields.entries.drop(4))){
    Text(if(list.first().key=="platform")"登录信息" else "分类与补充",Modifier.padding(start=6.dp),color=subdued,fontSize=14.sp)
    Panel{
     for((k,t) in list){
      if(k!=list.first().key)DividerLine(16)
      Input(t,item.text(k),!revealed&&(k=="pass"||k=="totp")){item=JSONObject(item.toString()).put(k,it)}
      if(k=="pass")TextButton(onClick={item=JSONObject(item.toString()).put(k,password(20))},modifier=Modifier.padding(start=6.dp)){Glyph("WandSparkles",18);Text(" 生成随机密码")}
      if(k=="group")Row(Modifier.horizontalScroll(rememberScrollState())){groups.forEach{g->TextButton(onClick={item=JSONObject(item.toString()).put(k,g)}){Text(g)}}}
     }
    }
   }
   Button(enabled=!busy&&item.title()!="未命名",onClick={save(item,editTag)},modifier=Modifier.fillMaxWidth().height(52.dp)){Text("保存修改")}
  }
 }
}




