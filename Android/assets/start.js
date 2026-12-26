const input=document.querySelector('#url');
function connect(){
  try {
    let addr=input.value.trim();
    if(!addr) throw Error();
    const u=new URL(addr.includes('://')?addr:'https://'+addr);
    if(u.protocol!=='https:'||u.pathname!=='/'||u.username||u.password||u.search||u.hash||!prompt('server',u.origin)) throw Error();
  }catch{
    document.querySelector('.error').textContent='请输入有效的 HTTPS 地址，仅包含域名或 IP 和端口。';
  }
}
document.querySelector('#go').onclick=connect;
input.onkeydown=e=>{if(e.key==='Enter')connect()};
