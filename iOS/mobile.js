'use strict';
// Local UI only. The native session owns network access and vault encryption.
const native = (op, args={}) => window.webkit.messageHandlers.vault.postMessage({op,...args});
let profile, readOnly=false;
const originalRun=run, originalSettings=settings;
const pendingWrites=new Set(['add','edit','more','use','saveGen','rowedit','rowtrash','rowstar','fav','batch','selectRows','erase','restore','restoreRow','clearTrash','csv','import','clearLegacyInfo','change']);
function fromNative(data){
  const checked=normalize(data);
  // Preserve extra columns from older versions while applying defaults for native records.
  checked.rows=checked.rows.map((r,i)=>({...data.rows[i],...r}));
  return {...data,...checked};
}
function syncState(info){
  readOnly=!info.online;
  sync=readOnly?'离线只读':'已同步';
  statusBar();
}
lock=function(){
  if(!db)return;
  epoch++;db=null;
  root.replaceChildren();dismiss(true);recent.clear();
  native('lock');
};
otp=source=>native('otp',{value:source});
copy=async function(text,token=epoch,record=null,what=''){
  if(!text||token!==epoch||!db)return;
  await native('copy',{value:text});
  if(record)recent.set(record.uid,now());
  toast((what||'内容')+'已复制 · 45 秒后清除');
};
logEvent=function(type,result='成功'){
  eventLog.unshift({time:new Date().toISOString(),type,result});
  eventLog=eventLog.slice(0,300);
  native('log',{list:eventLog}).catch(()=>{});
};
commit=async function(next,msg,after=()=>{}){
  need(!readOnly,'离线副本只读，请重新连接');
  const token=epoch;
  try{
    const tag=await native('save',{tag:etag,db:next});
    if(token!==epoch)return;
    etag=tag;
  }catch(error){
    sync='未保存';statusBar();
    throw error;
  }
  if(msg==='设置已保存')maskOverride=null;
  db=next;sync='已同步';logEvent(msg);
  dismiss(true);after();draw();syncBack();toast(msg);
};
refresh=async function(manual=false){
  if(!db||busy||sheet.open||selectedBatch||refreshing||(!manual&&readOnly))return;
  const token=epoch,prev=etag;
  refreshing=true;
  try{
    const next=await native('refresh',{tag:prev});
    if(token!==epoch||busy||sheet.open||prev!==etag||selectedBatch)return;
    if(next.db){
      db=fromNative(next.db);etag=next.tag;draw();toast('已同步其他设备的修改');
    }else if(manual)toast('已是最新版本');
    syncState(next);
  }catch(error){
    if(!db||token!==epoch)return;
    sync=readOnly?'离线只读':'连接中断';statusBar();
    if(manual)toast(error.message||'请重新连接');
  }finally{refreshing=false}
};
settings=function(){
  if(readOnly)return modal('离线只读',info('正在使用上次同步的加密副本。')+
    action('syncNow','重新连接','primary wide')+action('lock','立即锁定','secondary wide'));
  originalSettings();
  const heading=$('.settinglogo');
  heading.insertAdjacentHTML('afterend',
    '<div class="serverBox"><strong>'+esc(profile.name)+'</strong><small>'+esc(profile.host)+'</small>'+
    action('address','复制服务网址','quiet','Copy')+'</div>'+
    option('quickUnlock',profile.quick?'关闭面容或指纹解锁':'启用面容或指纹解锁','LockKeyhole'));
};
run=async function(a,v,b){
  if(!db)return;
  if(a==='address')return copy(profile.host,epoch,null,'网址');
  if(a==='quickUnlock'){
    if(!confirm(profile.quick?'关闭本机生物识别解锁？':'允许使用此设备已录入的面容或指纹解锁？'))return;
    profile.quick=await native('quick');dismiss(true);toast(profile.quick?'已启用生物识别':'已关闭生物识别');return;
  }
  if(a==='openSite')return native('open',{value:websiteUrl(v)});
  if(a==='logout'){
    if(confirm('断开本机授权并清除离线副本？服务器地址会保留。'))await native('logout');
    return;
  }
  if(a==='export')return native('export');
  if(a==='clearLog'){eventLog=[];await native('log',{list:[]});dismiss();return toast('日志已清空')}
  if(readOnly&&pendingWrites.has(a))return toast('离线副本只读，请先同步');

  if(a==='change')return modal('更换主密码',
    input('current','当前主密码','','','password')+input('newpw','新主密码','','至少 12 个字符','password')+input('again','确认新主密码','','','password')+
    info('更换后需要重新开启生物识别。历史备份仍使用原密码。'),action('ok','确认更换'),async()=>{
      const next=val('newpw');
      need(next===val('again')&&next.length>=12,'新密码至少 12 个字符，两次输入须一致');
      etag=await native('change',{old:val('current'),value:next,tag:etag});
      profile.quick=false;dismiss(true);toast('主密码已更换');
    });
  return originalRun(a,v,b);
};
async function openLibrary(){
  const {db:data,...settings}=await native('read');
  profile=settings;
  eventLog=await native('log');
  start(fromNative(data),null,'',profile.tag);
  syncState(profile);await native('ready');logEvent('解锁密码库');
}
openLibrary().catch(error=>{
  root.className='gate';
  root.innerHTML='<main class="gatecard">'+mark+'<h1>未能打开密码库</h1>'+info(error.message)+'<button class="primary wide">返回解锁</button></main>';
  root.querySelector('button').onclick=()=>native('lock');
});

function edgeBack(){
 if(!db||busy)return;
 if(sheet.open)return dismiss();
 if(opened||selectedBatch||mode===savedMode||(mode==='me'&&activePanel)){
  navigateBack();syncBack();return;
 }
 if(q){q='';draw();return}
 if(mobile.matches&&tabCode(mode)!=='home')changeTab('home');
}


// A focused field can outlive the software keyboard, especially after Android Back.
(()=>{
 const viewport=window.visualViewport;
 const html=document.documentElement;
 let width=innerWidth,full=innerHeight,frame;
 function update(){
  const field=document.activeElement;
  const editing=field?.id==='genName'||field?.id==='query';
  if(width!==innerWidth||!editing){width=innerWidth;full=innerHeight}
  full=Math.max(full,innerHeight);
  const bottom=viewport?Math.min(innerHeight,viewport.offsetTop+viewport.height):innerHeight;
  const typing=editing && full-bottom>90;
  html.classList.toggle('typing',typing);
  html.style.setProperty('--covered',(typing?Math.max(0,innerHeight-bottom):0)+'px');
  if(field?.id!=='genName')return;
  const list=document.getElementById('records');
  if(!list)return;
  const area=list.getBoundingClientRect();
  const row=field.closest('.saveline').getBoundingClientRect();
  const low=Math.min(area.bottom,bottom)-16;
  const high=Math.max(area.top,viewport?.offsetTop||0)+8;
  if(row.bottom>low)list.scrollTop+=row.bottom-low;
  else if(row.top<high)list.scrollTop-=high-row.top;
 }
 function queue(){cancelAnimationFrame(frame);frame=requestAnimationFrame(update)}
 function settle(){queue();setTimeout(queue,100);setTimeout(queue,360);setTimeout(queue,650)}
 addEventListener('focusin',settle);addEventListener('focusout',settle);
 addEventListener('resize',queue);viewport?.addEventListener('resize',queue);
 viewport?.addEventListener('scroll',queue);
 document.addEventListener('keydown',e=>{
  if(e.target.id==='genName'&&e.key==='Enter'&&!e.isComposing&&e.keyCode!==229){
   e.preventDefault();e.target.blur();
  }
 },true);
})();
