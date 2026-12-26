function androidBack(){
  if(busy) return true;
  if(recipient&&db)return false;
  if(sheet.open){dismiss();return true}
  if(!db)return false;
  if(mobile.matches && (opened||selectedBatch||mode===savedMode||(mode==='me'&&activePanel))){
    navigateBack();syncBack();return true;
  }
  if(q){q='';draw();return true}
  if(mobile.matches && tabCode(mode)!=='home'){changeTab('home');return true}
  return false;
}
function backgroundLock(){
  if(db)lock();
  else if(busy){setTimeout(backgroundLock,300);return}
  else if($('#master'))$('#master').value='';
}
function changeServer(){
  if(failed||draftBox)return toast('请先解锁并处理未保存的内容');
  if(confirm('切换服务将清除本机缓存、生物识别和设备登录状态。重新连接需要设备访问码。'))prompt('reset','');
}
let offline=false, verifying=null;
const recipient=prompt('recipient','') || '';
function verified(id,value){
  if(verifying?.id===id){
    verifying.finish(value);
    verifying=null;
  }
}
function biometrics(raw=''){
  return new Promise((resolve,reject)=>{
    const id=uid();
    const timer=setTimeout(()=>verified(id,''),45000);
    verifying={id,finish(value){
      clearTimeout(timer);
      if(value)resolve(value);
      else reject(Error('未完成验证，请使用主密码或检查系统强生物识别设置'));
    }};
    Device.verify(raw,id);
  });
}
function rememberBox(box){
  if(!Device.cache(JSON.stringify(box)))toast('本机缓存写入失败');
}
function securityOptions(){
  if(demo||recipient)return '';
  return option('quickUnlock',Device.enabled()?'关闭生物识别':'开启面容或指纹解锁','LockKeyhole')+
    option('provider','启用系统自动填充','KeyRound')+
    option('dropCache','清除本机离线副本','Trash2','','danger');
}
function setupQuick(){
  if(Device.enabled()){
    if(confirm('关闭此设备的生物识别解锁？')){
      Device.forget();dismiss(true);toast('已关闭生物识别');
    }
    return;
  }
  modal('面容或指纹解锁',info('输入主密码，再通过系统验证。生物信息由 Android 管理，新增指纹后可能需要重新开启。')+
    input('confirmMaster','主密码','','','password'),action('ok','继续'),async()=>{
    const token=epoch;
    const exportable=await derive(val('confirmMaster'),salt,true);
    $('#confirmMaster').value='';
    await unseal(await seal({check:true},key,salt),exportable);
    if(epoch!==token)return;
    const raw=await crypto.subtle.exportKey('raw',exportable);
    await biometrics(b64(raw));
    if(token===epoch){dismiss(true);toast('已启用生物识别')}
  });
}
function chooseCredential(){
  const accounts=db.rows.filter(d=>!d.trash&&d.pass);
  modal('选择填入的账号',info('请求应用 · '+recipient)+input('findAccount','搜索账号','','名称或用户名')+
    '<div id="matches"></div>');
  const update=()=>{
    const query=val('findAccount').toLowerCase();
    $('#matches').innerHTML=accounts.filter(d=>[d.platform,d.name,d.user,d.link].join(' ').toLowerCase().includes(query))
      .map(d=>option('fillAccount',label(d)+' · '+(isHidden()?'••••':d.user),'KeyRound',d.uid)).join('')||info('没有匹配的账号');
  };
  $('#findAccount').oninput=update;update();
}
function cacheGate(){
  const local=Device.read();
  if(!local)return toast('没有可用的离线副本');
  const snap=JSON.parse(local);
  gate('offline','只读副本 · '+new Date(snap.time).toLocaleString());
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
