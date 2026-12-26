package cn.mimaji.personal

import android.os.Bundle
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
private fun password(n:Int)=(1..n).map{"abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789@!#-+".let{it[rng.nextInt(it.length)]}}.joinToString("")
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
@OptIn(ExperimentalLayoutApi::class)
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
  super.onCreate(state);enableEdgeToEdge()
  window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
  host=prefs.getString("origin","").orEmpty()
  if(host=="https://setup.invalid")host=""
  device=Device(this,host);quick=device.enabled()
  if(host.isNotEmpty()){cache();runJob{sync()}}
  setContent{
   MaterialTheme(colorScheme=if(isSystemInDarkTheme())darkColorScheme(primary=Color(0xff96beff)) else lightColorScheme(primary=Color(0xff1865d7),background=Color(0xffeff4fc))){
    androidx.compose.runtime.key(epoch){Surface(Modifier.fillMaxSize(),color=MaterialTheme.colorScheme.background){
     if(db==null)Gate() else Library(db!!)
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
  manager.setPrimaryClip(clip);message="已复制"
  lifecycleScope.launch{delay(45000);if(manager.primaryClipDescription?.extras?.getString("id")==id)manager.clearPrimaryClip()}
 }
 private fun fresh(kind:String="登录账号")=JSONObject().put("uid",UUID.randomUUID().toString()).put("kind",kind)
 @Composable private fun Input(title:String,value:String,secret:Boolean=false,change:(String)->Unit){
  OutlinedTextField(value,change,label={Text(title)},modifier=Modifier.fillMaxWidth(),shape=RoundedCornerShape(17.dp),singleLine=title!="备注",
   visualTransformation=if(secret)PasswordVisualTransformation() else VisualTransformation.None,
   keyboardOptions=if(secret)KeyboardOptions(keyboardType=KeyboardType.Password) else KeyboardOptions.Default)
 }
 @Composable private fun Notice(){
  if(busy)LinearProgressIndicator(Modifier.fillMaxWidth())
  if(message.isNotEmpty())Text(message,color=MaterialTheme.colorScheme.primary,modifier=Modifier.padding(10.dp))
 }
 @Composable private fun Gate(){
  var address by remember{mutableStateOf(host)}
  var setup by remember{mutableStateOf(host.isEmpty())}
  var code by remember{mutableStateOf("")}
  var pass by remember{mutableStateOf("")}
  Column(Modifier.safeDrawingPadding().imePadding().verticalScroll(rememberScrollState()).padding(24.dp),verticalArrangement=Arrangement.spacedBy(14.dp,Alignment.CenterVertically)){
   Icon(Icons.Default.Lock,null,Modifier.size(58.dp),tint=MaterialTheme.colorScheme.primary)
   Text("密码集",style=MaterialTheme.typography.displaySmall,fontWeight=FontWeight.Bold)
   if(setup){
    Input("密码集 HTTPS 地址",address){address=it}
    if(host.isNotEmpty())Text("切换服务将清除本机旧缓存和快捷解锁")
    Button(onClick={runJob{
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
    Text(host)
    if(needCode){
     Input("设备访问码",code,true){code=it}
     Button(onClick={val s=code;code="";runJob{sync(s)}},enabled=!busy){Text("验证设备")}
    }
    if(box!=null){
     if(readOnly)Text("离线副本 · 只读")
     Input("主密码",pass,true){pass=it}
     Button(onClick={unlock(pass);pass=""},enabled=!busy&&pass.isNotEmpty(),modifier=Modifier.fillMaxWidth()){Text("解锁")}
     if(quick)TextButton(onClick={token=UUID.randomUUID().toString();device.verify("",token)},enabled=!busy){Text("指纹或面容解锁")}
    }
    TextButton(onClick={runJob{sync()}}){Text("重新连接")}
    TextButton(onClick={setup=true;pass="";code=""},enabled=!busy){Text("切换服务器")}
   }
   Notice()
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
  Scaffold(modifier=Modifier.imePadding(),bottomBar={
   if(edit==null&&current==null&&!WindowInsets.isImeVisible){
    NavigationBar(containerColor=MaterialTheme.colorScheme.background){
     tabs.forEachIndexed{i,title->NavigationBarItem(selected=tab==i,onClick={tab=i;query="";revealed=false},
      icon={Icon(listOf(Icons.Default.Lock,Icons.Default.DateRange,Icons.Default.AddCircle,Icons.Default.Person)[i],title)},label={Text(title)})}
    }
   }
  }){padding->
   Column(Modifier.padding(padding).padding(horizontal=18.dp)){
    Row(verticalAlignment=Alignment.CenterVertically){
     if(edit!=null||current!=null)IconButton(onClick={if(!busy)back()}){Icon(Icons.Default.ArrowBack,"返回")}
     Text(if(edit!=null)"编辑记录" else if(current!=null)"账号详情" else tabs[tab],Modifier.weight(1f),style=MaterialTheme.typography.headlineMedium,fontWeight=FontWeight.Bold)
     TextButton(onClick={revealed=!revealed}){Text(if(revealed)"隐藏" else "显示")}
     if(tab==0 && current==null && edit==null && !readOnly)FilledIconButton(onClick={editTag=tag;editing=fresh()}){Icon(Icons.Default.Add,"新建")}
    }
    if(readOnly)Text("离线只读")
    Notice()
    when{
     edit!=null->Editor(edit,groups)
     current!=null->Detail(current,tick)
     tab==3->Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(12.dp)){
      Text(host)
      Button(onClick={runJob{sync()}}){Text("立即同步")}
      OutlinedButton(onClick={if(quick){device.forget();quick=false}else{token=UUID.randomUUID().toString();device.verify(enc(key!!),token)}}){Text(if(quick)"关闭生物识别" else "启用生物识别")}
      OutlinedButton(onClick={startActivity(Intent(android.provider.Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE,Uri.parse("package:"+packageName)))}){Text("系统自动填充")}
      Button(onClick={lock()}){Text("立即锁定")}
      Text("密码集 2.0.0 · 原生版")
     }
     else->{
      val rows=all.filter{r->
       (r.optLong("trash")>0)==(tab==0&&filter=="回收站") && when(tab){
        1->r.text("totp").isNotBlank()
        2->r.text("kind")=="生成的密码"
        else->(filter=="全部"||filter=="回收站"||filter=="收藏"&&r.optBoolean("fav")||r.text("group")==filter)&&listOf("name","platform","user","link","group","tags").any{r.text(it).contains(query,true)}
       }
      }
      LazyColumn(verticalArrangement=Arrangement.spacedBy(9.dp),contentPadding=PaddingValues(vertical=12.dp)){
       if(tab==0){
        item{Input("搜索账号、名称或网站",query){query=it}}
        item{Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)){
         (listOf("全部","收藏","回收站")+groups).distinct().forEach{g->FilterChip(filter==g,{filter=g},{Text(g)})}
        }}
       }
       if(tab==2){
        item{Text(if(revealed)generated else "••••  ••••  ••••",style=MaterialTheme.typography.headlineSmall,color=MaterialTheme.colorScheme.primary)}
        item{Text("密码长度  "+size);Slider(size.toFloat(),{size=it.toInt();generated=password(size)},valueRange=12f..64f)}
        item{Row{TextButton(onClick={generated=password(size)}){Text("重新生成")};Button(onClick={copy(generated)}){Text("复制密码")}}}
        item{Input("记录名称（可选）",name){name=it}}
        item{Button(onClick={save(fresh("生成的密码").put("platform",name.ifBlank{"随机密码"}).put("pass",generated)){name="";generated=password(size)}},enabled=!busy&&!readOnly){Text("保存记录")}}
       }
       if(rows.isEmpty())item{Text("暂无记录")}
       items(rows,key={it.text("uid")}){r->
        val value=if(tab==1)otp(r.text("totp"),tick) else r.text("pass")
        Surface(onClick={selected=r.text("uid")},shape=RoundedCornerShape(20.dp),color=MaterialTheme.colorScheme.surface){
         Row(Modifier.padding(14.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)){
          Surface(shape=RoundedCornerShape(13.dp),color=MaterialTheme.colorScheme.primaryContainer){Text(r.title().take(1),Modifier.padding(11.dp),fontWeight=FontWeight.Bold)}
          Column(Modifier.weight(1f)){Text(r.title(),fontWeight=FontWeight.Bold,maxLines=1);Text(if(tab==1)value else r.text("user"),maxLines=1,color=MaterialTheme.colorScheme.onSurfaceVariant)}
          if(value.isNotEmpty())TextButton(onClick={copy(value)}){Text("复制")}
         }
        }
       }
      }
     }
    }
   }
  }
 }
 @Composable private fun Detail(r:JSONObject,tick:Long){
  Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(10.dp)){
   Text(r.title(),style=MaterialTheme.typography.titleLarge)
   if(recipient().isNotEmpty())Button(onClick={fill(r.text("user"),r.text("pass"))}){Text("填入 "+recipient())}
   for((k,t) in fields)if(r.text(k)!="")Value(t,r.text(k),k=="pass"||k=="totp")
   val code=otp(r.text("totp"),tick)
   if(code!="")Value("验证码",code,false)
   for(k in listOf("fields","refs","history")){
    val a=r.optJSONArray(k)?:continue
    for(i in 0 until a.length()){val f=a.getJSONObject(i);Value(f.text("name"),f.text("value"),true)}
   }
   val u=Uri.parse(r.text("link"))
   if(u.scheme in listOf("http","https") && u.host!=null)TextButton(onClick={runCatching{startActivity(Intent(Intent.ACTION_VIEW,u))}}){Text("打开网站")}
   if(!readOnly){
    Button(onClick={editTag=tag;editing=JSONObject(r.toString())}){Text("编辑")}
    TextButton(onClick={save(JSONObject(r.toString()).put("fav",!r.optBoolean("fav")))}){Text(if(r.optBoolean("fav"))"取消收藏" else "收藏")}
    TextButton(onClick={save(JSONObject(r.toString()).put("trash",if(r.optLong("trash")==0L)System.currentTimeMillis() else 0L)){selected=""}}){Text(if(r.optLong("trash")==0L)"移入回收站" else "恢复")}
   }
  }
 }
 @Composable private fun Value(title:String,value:String,secret:Boolean){
  Surface(onClick={copy(value)},shape=RoundedCornerShape(15.dp),modifier=Modifier.fillMaxWidth()){
   Column(Modifier.padding(14.dp)){Text(title,color=MaterialTheme.colorScheme.primary);Text(if(secret&&!revealed)"••••••••" else value)}
  }
 }
 private val fields=mapOf("platform" to "平台","name" to "名称","user" to "账号","pass" to "密码","group" to "分组","link" to "网址","totp" to "验证码密钥","tags" to "标签","note" to "备注")
 @Composable private fun Editor(r:JSONObject,groups:List<String>){
  var item by remember(r){mutableStateOf(r)}
  Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)){
   for((k,t) in fields){
    Input(t,item.text(k),!revealed&&(k=="pass"||k=="totp")){item=JSONObject(item.toString()).put(k,it)}
    if(k=="pass")TextButton(onClick={item=JSONObject(item.toString()).put(k,password(20))}){Text("生成随机密码")}
    if(k=="group")Row(Modifier.horizontalScroll(rememberScrollState())){groups.forEach{g->TextButton(onClick={item=JSONObject(item.toString()).put(k,g)}){Text(g)}}}
   }
   Button(enabled=!busy&&item.title()!="未命名",onClick={save(item,editTag)}){Text("保存修改")}
  }
 }
}
